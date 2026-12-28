//! Butun server haqiqiy PostgreSQL va soxta Google/Apple bilan sinaladi.
//!
//! `#[sqlx::test]` har testga yangi bo'sh baza yaratib, jadvallarini tuzadi.
//! Buning uchun `DATABASE_URL` kerak: `compose.dev.yml` ga qarang.

use std::{
    path::PathBuf,
    process::Command,
    sync::{Arc, Mutex},
    time::Duration,
};

use axum::{
    Json, Router,
    extract::{Path, State},
    http::StatusCode,
    routing::post,
};
use serde_json::{Value, json};
use sqlx::PgPool;
use tokio::{net::TcpListener, sync::Semaphore};

use crate::{
    App, auth,
    config::ApnsConfig,
    push::{Apns, Fcm, Push},
    router,
};

const PASSWORD: &str = "juda-uzun-parol";
const PNG: &[u8] = b"\x89PNG\r\n\x1a\nqolgani";

/// Soxta Google va Apple qabul qilgan xabarlar.
type Inbox = Arc<Mutex<Vec<(String, Value)>>>;

struct Server {
    url: String,
    /// Cookie'larni brauzerdek eslab qoladi.
    http: reqwest::Client,
    inbox: Inbox,
    images: PathBuf,
}

async fn serve(router: Router) -> String {
    let listener = TcpListener::bind("127.0.0.1:0").await.unwrap();
    let url = format!("http://{}", listener.local_addr().unwrap());
    tokio::spawn(async move { axum::serve(listener, router).await.unwrap() });
    url
}

/// Ishlatib tashlanadigan kalit: haqiqiysi repoda turmasin.
fn new_key(args: &[&str]) -> Vec<u8> {
    let output = Command::new("openssl").args(args).output().unwrap();
    assert!(output.status.success());
    output.stdout
}

async fn fake_fcm(
    State(inbox): State<Inbox>,
    Json(body): Json<Value>,
) -> (StatusCode, Json<Value>) {
    let token = body["message"]["token"].as_str().unwrap().to_owned();
    if token.starts_with("ochirilgan") {
        let details = json!([{ "errorCode": "UNREGISTERED" }]);
        return (
            StatusCode::NOT_FOUND,
            Json(json!({ "error": { "details": details } })),
        );
    }
    inbox.lock().unwrap().push((token, body));
    (StatusCode::OK, Json(json!({})))
}

async fn fake_apns(
    State(inbox): State<Inbox>,
    Path(token): Path<String>,
    Json(body): Json<Value>,
) -> (StatusCode, Json<Value>) {
    if token.starts_with("ochirilgan") {
        return (StatusCode::GONE, Json(json!({ "reason": "Unregistered" })));
    }
    inbox.lock().unwrap().push((token, body));
    (StatusCode::OK, Json(json!({})))
}

async fn start(db: PgPool) -> Server {
    let inbox = Inbox::default();
    let push_url = serve(
        Router::new()
            .route(
                "/token",
                post(|| async { Json(json!({ "access_token": "ruxsat", "expires_in": 3600 })) }),
            )
            .route("/v1/projects/{project}/{action}", post(fake_fcm))
            .route("/3/device/{token}", post(fake_apns))
            .with_state(inbox.clone()),
    )
    .await;

    auth::add_admin(&db, "admin", PASSWORD).await.unwrap();

    let http = reqwest::Client::new();
    let rsa = String::from_utf8(new_key(&["genrsa", "2048"])).unwrap();
    let account = json!({
        "project_id": "sinov",
        "client_email": "a@b",
        "private_key": rsa,
        "token_uri": format!("{push_url}/token"),
    });
    let ec = new_key(&[
        "genpkey",
        "-algorithm",
        "EC",
        "-pkeyopt",
        "ec_paramgen_curve:P-256",
    ]);
    let apns = ApnsConfig {
        key_file: PathBuf::new(),
        key_id: "KALIT".into(),
        team_id: "JAMOA".into(),
        topic: "com.patzer2gm.app".into(),
        sandbox: false,
    };
    let push = Push {
        fcm: Some(Fcm::with_host(http.clone(), account.to_string().as_bytes(), &push_url).unwrap()),
        apns: Some(Apns::with_host(http, &apns, &ec, &push_url).unwrap()),
    };

    let images = std::env::temp_dir().join(format!("p2g-{}", rand::random::<u64>()));
    std::fs::create_dir_all(&images).unwrap();
    let app = App {
        db,
        push: Arc::new(push),
        images: images.clone(),
        public_url: "https://api.example".into(),
        login_gate: Arc::new(Semaphore::new(1)),
    };
    let url = serve(router(app, &images.join("panel-yoq"))).await;
    Server {
        url,
        http: reqwest::Client::new(),
        inbox,
        images,
    }
}

impl Server {
    async fn login(&self, password: &str) -> reqwest::Response {
        self.http
            .post(format!("{}/api/admin/login", self.url))
            .json(&json!({ "login": "admin", "password": password }))
            .send()
            .await
            .unwrap()
    }

    /// Kirgan adminning cookie'si.
    async fn cookie(&self) -> String {
        let response = self.login(PASSWORD).await;
        assert_eq!(response.status(), 200);
        let header = response.headers()["set-cookie"].to_str().unwrap();
        for part in ["HttpOnly", "Secure", "SameSite=Strict"] {
            assert!(header.contains(part), "{part} yo'q: {header}");
        }
        header.split(';').next().unwrap().to_owned()
    }

    async fn register(&self, token: &str, platform: &str, language: &str) -> StatusCode {
        self.http
            .put(format!("{}/api/devices", self.url))
            .json(&json!({ "token": token, "platform": platform, "language": language }))
            .send()
            .await
            .unwrap()
            .status()
    }

    async fn upload(&self, cookie: &str, image: &'static [u8]) -> reqwest::Response {
        self.http
            .post(format!("{}/api/admin/media", self.url))
            .header("cookie", cookie)
            .body(image)
            .send()
            .await
            .unwrap()
    }

    async fn publish(
        &self,
        cookie: &str,
        texts: Value,
        image: Option<&'static [u8]>,
    ) -> reqwest::Response {
        let mut name = None;
        if let Some(image) = image {
            let response = self.upload(cookie, image).await;
            assert_eq!(response.status(), 201);
            name = Some(response.json::<Value>().await.unwrap()["name"].clone());
        }
        self.http
            .post(format!("{}/api/admin/posts", self.url))
            .header("cookie", cookie)
            .json(&json!({ "texts": texts, "image": name }))
            .send()
            .await
            .unwrap()
    }

    async fn delete(&self, path: &str, cookie: &str) -> StatusCode {
        self.http
            .delete(format!("{}{path}", self.url))
            .header("cookie", cookie)
            .send()
            .await
            .unwrap()
            .status()
    }

    async fn put(&self, path: &str, cookie: &str, body: Value) -> StatusCode {
        self.http
            .put(format!("{}/api/admin/{path}", self.url))
            .header("cookie", cookie)
            .json(&body)
            .send()
            .await
            .unwrap()
            .status()
    }

    async fn change_password(&self, cookie: &str, current: &str, new: &str) -> StatusCode {
        let body = json!({ "current": current, "new": new });
        self.put("password", cookie, body).await
    }

    async fn get(&self, path: &str, cookie: &str) -> Value {
        let response = self
            .http
            .get(format!("{}{path}", self.url))
            .header("cookie", cookie)
            .send()
            .await
            .unwrap();
        assert_eq!(response.status(), 200, "{path}");
        response.json().await.unwrap()
    }

    /// Eng yangi post hammaga yuborilib bo'lguncha kutadi.
    async fn finished_post(&self, cookie: &str) -> Value {
        for _ in 0..100 {
            let posts = self.get("/api/admin/posts", cookie).await;
            if posts[0]["finished"] == true {
                return posts[0].clone();
            }
            tokio::time::sleep(Duration::from_millis(50)).await;
        }
        panic!("Yuborish tugamadi");
    }
}

impl Drop for Server {
    fn drop(&mut self) {
        std::fs::remove_dir_all(&self.images).ok();
    }
}

#[sqlx::test]
async fn post_hammaga_oz_tilida_boradi(db: PgPool) {
    let server = start(db).await;
    let cookie = server.cookie().await;
    for (token, platform, language) in [
        ("android-token-0001", "android", "ru"),
        ("iphone-token-00001", "ios", "en"),
        ("windows-token-0001", "windows", "uz"),
        ("ochirilgan-android-1", "android", "uz"),
        ("ochirilgan-iphone-1", "ios", "uz"),
    ] {
        assert_eq!(server.register(token, platform, language).await, 204);
    }

    let texts = json!({
        "uz": { "title": "Yangilik", "text": "Salom" },
        "ru": { "title": "Новость", "text": "Привет" },
        "en": { "title": "", "text": " " },
    });
    let response = server.publish(&cookie, texts, Some(PNG)).await;
    assert_eq!(response.status(), 201);

    let post = server.finished_post(&cookie).await;
    assert_eq!(post["delivered"], 2);
    assert_eq!(post["failed"], 2);

    let mut inbox = server.inbox.lock().unwrap().clone();
    inbox.sort_by(|a, b| a.0.cmp(&b.0));
    assert_eq!(inbox.len(), 2);
    let android = &inbox[0].1["message"];
    assert_eq!(android["notification"]["title"], "Новость");
    assert_eq!(android["data"]["post"], "1");
    let image = android["notification"]["image"].as_str().unwrap();
    assert!(image.starts_with("https://api.example/images/"));
    // Inglizchasi yozilmagan, o'zbekchasi boradi.
    assert_eq!(inbox[1].1["aps"]["alert"]["title"], "Yangilik");

    // Ilovasi o'chirilgan ikkita qurilma ro'yxatdan chiqdi.
    let stats = server.get("/api/admin/stats", &cookie).await;
    assert_eq!(
        (&stats["android"], &stats["ios"], &stats["windows"]),
        (&json!(1), &json!(1), &json!(1))
    );
}

#[sqlx::test]
async fn ilova_postlarni_oqiydi(db: PgPool) {
    let server = start(db).await;
    let cookie = server.cookie().await;
    for number in 1..=2 {
        let texts = json!({
            "uz": { "title": format!("Post {number}"), "text": "Matn" },
            "ru": { "title": format!("Пост {number}"), "text": "Текст" },
        });
        let image = (number == 2).then_some(PNG);
        assert_eq!(server.publish(&cookie, texts, image).await.status(), 201);
        server.finished_post(&cookie).await;
    }
    // Cookie'siz ham o'qiladi.
    let feed = server.get("/api/posts?language=ru", "").await;
    assert_eq!(feed[0]["title"], "Пост 2");
    assert_eq!(feed[1]["title"], "Пост 1");
    // Chiqarilgan ilovalar vaqtni unix soniyada kutadi.
    let age = crate::now() - feed[0]["created_at"].as_i64().unwrap();
    assert!((0..60).contains(&age), "{age}");
    let feed = server.get("/api/posts?language=en&after=1", "").await;
    assert_eq!(feed.as_array().unwrap().len(), 1);
    assert_eq!(feed[0]["title"], "Post 2");

    // Rasm ochiladi, post bilan birga o'chadi.
    let name = feed[0]["image"]
        .as_str()
        .unwrap()
        .rsplit('/')
        .next()
        .unwrap()
        .to_owned();
    let image = format!("{}/images/{name}", server.url);
    let response = server.http.get(&image).send().await.unwrap();
    assert_eq!(response.bytes().await.unwrap(), PNG);
    assert_eq!(server.delete("/api/admin/posts/2", "").await, 401);
    // Ishlatilayotgan rasm o'chmaydi.
    let media = server.get("/api/admin/media", &cookie).await;
    assert_eq!(media[0]["used"], 1);
    let media = format!("/api/admin/media/{}", media[0]["id"]);
    assert_eq!(server.delete(&media, &cookie).await, 400);
    assert_eq!(server.delete("/api/admin/posts/2", &cookie).await, 204);
    assert_eq!(server.delete("/api/admin/posts/2", &cookie).await, 404);
    // Rasm kutubxonada qoladi, endi uni o'chirsa bo'ladi.
    assert_eq!(server.http.get(&image).send().await.unwrap().status(), 200);
    assert_eq!(server.delete(&media, &cookie).await, 204);
    assert_eq!(server.http.get(&image).send().await.unwrap().status(), 404);

    let journal = server.get("/api/admin/audit", &cookie).await;
    let actions: Vec<_> = journal
        .as_array()
        .unwrap()
        .iter()
        .map(|entry| entry["action"].as_str().unwrap())
        .collect();
    assert_eq!(
        actions,
        [
            "media_deleted",
            "post_deleted",
            "post_created",
            "post_created",
            "login"
        ]
    );
    assert_eq!(journal[1]["details"]["title"], "Post 2");
}

#[sqlx::test]
async fn parol_almashsa_boshqa_joylardan_chiqadi(db: PgPool) {
    const NEW: &str = "yangi-uzun-parol";
    let server = start(db).await;
    let (here, there) = (server.cookie().await, server.cookie().await);
    assert_eq!(server.change_password(&here, "notogri", NEW).await, 400);
    assert_eq!(server.change_password(&here, PASSWORD, "qisqa").await, 400);
    assert_eq!(server.get("/api/admin/me", &there).await["login"], "admin");

    assert_eq!(server.change_password(&here, PASSWORD, NEW).await, 204);
    assert_eq!(server.delete("/api/admin/sessions/0", &there).await, 401);
    assert_eq!(server.login(PASSWORD).await.status(), 400);
    assert_eq!(server.login(NEW).await.status(), 200);

    // Hozirgisi birinchi turadi, boshqasini yopsa bo'ladi.
    let sessions = server.get("/api/admin/sessions", &here).await;
    assert_eq!(sessions.as_array().unwrap().len(), 2);
    assert_eq!(sessions[0]["current"], true);
    let other = format!("/api/admin/sessions/{}", sessions[1]["id"]);
    assert_eq!(server.delete(&other, &here).await, 204);
    let sessions = server.get("/api/admin/sessions", &here).await;
    assert_eq!(sessions.as_array().unwrap().len(), 1);
}

#[sqlx::test]
async fn kirmagan_odam_hech_narsa_qila_olmaydi(db: PgPool) {
    let server = start(db).await;
    assert_eq!(server.login("notogri-parol-123").await.status(), 400);
    let texts = json!({ "uz": { "title": "A", "text": "B" } });
    let soxta = "patzer2gm_admin=soxta";
    assert_eq!(server.publish(soxta, texts, None).await.status(), 401);
    assert_eq!(server.upload(soxta, PNG).await.status(), 401);
    for path in [
        "me", "stats", "posts", "media", "audit", "sessions", "config",
    ] {
        let url = format!("{}/api/admin/{path}", server.url);
        assert_eq!(server.http.get(url).send().await.unwrap().status(), 401);
    }

    // Chiqqandan keyin eski cookie ishlamaydi.
    let cookie = server.cookie().await;
    assert_eq!(server.get("/api/admin/me", &cookie).await["login"], "admin");
    server
        .http
        .post(format!("{}/api/admin/logout", server.url))
        .header("cookie", &cookie)
        .send()
        .await
        .unwrap();
    let texts = json!({ "uz": { "title": "A", "text": "B" } });
    assert_eq!(server.publish(&cookie, texts, None).await.status(), 401);
}

#[sqlx::test]
async fn notogri_malumot_qabul_qilinmaydi(db: PgPool) {
    let server = start(db).await;
    assert_eq!(server.register("qisqa", "ios", "uz").await, 400);
    assert_eq!(
        server
            .register("../../yomon/manzil/token", "ios", "uz")
            .await,
        400
    );
    assert_eq!(
        server.register("android-token-0001", "linux", "uz").await,
        422
    );

    let cookie = server.cookie().await;
    let full = json!({ "title": "A", "text": "B" });
    for texts in [
        json!({ "ru": full }),
        json!({ "uz": { "title": "A", "text": "" } }),
        json!({ "uz": { "title": "A".repeat(101), "text": "B" } }),
    ] {
        assert_eq!(server.publish(&cookie, texts, None).await.status(), 400);
    }
    assert_eq!(server.upload(&cookie, b"<svg>").await.status(), 400);
    let response = server
        .http
        .post(format!("{}/api/admin/posts", server.url))
        .header("cookie", &cookie)
        .json(&json!({ "texts": { "uz": full }, "image": "../../yoq.png" }))
        .send()
        .await
        .unwrap();
    assert_eq!(response.status(), 400);
    let posts = server.get("/api/admin/posts", &cookie).await;
    assert_eq!(posts, json!([]));
}

#[sqlx::test]
async fn ilova_sozlamalari_platforma_boyicha_ozgaradi(db: PgPool) {
    let server = start(db).await;
    let cookie = server.cookie().await;
    let on = json!({ "enabled": true, "min_build": 0, "percent": 100 });
    let config = server.get("/api/config?platform=android", "").await;
    assert_eq!(config["features"].as_object().unwrap().len(), 6);
    assert_eq!(config["features"]["video"], on);
    assert_eq!(config["release"]["latest"], 0);

    let rule = json!({ "enabled": true, "min_build": 12, "percent": 30 });
    let video = "features/video/android";
    assert_eq!(server.put(video, "", rule.clone()).await, 401);
    assert_eq!(server.put(video, &cookie, rule.clone()).await, 204);
    let wrong = json!({ "enabled": true, "min_build": 0, "percent": 101 });
    assert_eq!(server.put(video, &cookie, wrong).await, 400);
    assert_eq!(
        server
            .put("features/yoq/android", &cookie, rule.clone())
            .await,
        404
    );
    let android = server.get("/api/config?platform=android", "").await;
    assert_eq!(android["features"]["video"], rule);
    let ios = server.get("/api/config?platform=ios", "").await;
    assert_eq!(ios["features"]["video"], on);

    let release = |latest: i32, minimum: i32, url: &str| {
        json!({
            "latest": latest, "minimum": minimum, "url": url,
            "message": { "uz": " Yangi darslar ", "ru": " " },
        })
    };
    let ios = "versions/ios";
    for wrong in [release(5, 6, "https://a"), release(5, 1, "http://a")] {
        assert_eq!(server.put(ios, &cookie, wrong).await, 400);
    }
    assert_eq!(
        server.put(ios, &cookie, release(9, 3, "https://a")).await,
        204
    );
    let config = server.get("/api/config?platform=ios", "").await;
    assert_eq!(
        config["release"],
        json!({ "latest": 9, "minimum": 3, "url": "https://a", "message": { "uz": "Yangi darslar" } })
    );
    let journal = server.get("/api/admin/audit", &cookie).await;
    assert_eq!(journal[0]["action"], "version_changed");
    assert_eq!(journal[1]["details"]["percent"], 30);
}
