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
use sha2::{Digest, Sha256};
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
    crate::lessons::seed(&db).await.unwrap();
    crate::puzzles::seed(&db).await.unwrap();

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

    /// Ilovadan, cookie'siz.
    async fn post(&self, path: &str, body: Value) -> StatusCode {
        self.http
            .post(format!("{}/api/{path}", self.url))
            .json(&body)
            .send()
            .await
            .unwrap()
            .status()
    }

    async fn admin_post(&self, path: &str, cookie: &str, body: Value) -> reqwest::Response {
        self.http
            .post(format!("{}/api/admin/{path}", self.url))
            .header("cookie", cookie)
            .json(&body)
            .send()
            .await
            .unwrap()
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
        "me",
        "stats",
        "posts",
        "media",
        "audit",
        "sessions",
        "config",
        "statistics?days=7",
        "crashes",
        "crashes/1",
        "feedback",
        "lessons",
        "releases/lessons",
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
    assert_eq!(config["features"].as_object().unwrap().len(), 7);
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

fn install(id: char, platform: &str, build: i32) -> Value {
    json!({
        "id": id.to_string().repeat(32), "platform": platform, "build": build, "language": "uz",
    })
}

#[sqlx::test]
async fn statistika_yigiladi_va_ochiriladi(db: PgPool) {
    let server = start(db.clone()).await;
    let cookie = server.cookie().await;
    let send = |install: Value, events: Value| {
        server.post("events", json!({ "install": install, "events": events }))
    };
    let phone = install('a', "android", 7);
    let events = json!([
        { "name": "open", "ago": 0 },
        { "name": "analysis_started", "detail": "game", "ago": 0 },
        { "name": "lesson_left", "detail": "italian", "value": 3, "ago": 5 },
        { "name": "lesson_left", "detail": "italian", "value": 5, "ago": 0 },
    ]);
    assert_eq!(send(phone.clone(), events).await, 204);
    // Qurilma soati adashgan bo'lsa ham ikki kundan oshmaydi.
    let late = json!([{ "name": "open", "ago": i32::MAX }]);
    assert_eq!(send(install('b', "ios", 3), late).await, 204);

    // Yangilikni ikki kishi ko'rdi, biri ikki marta. Bildirishnomani biri bosdi.
    let texts = json!({ "uz": { "title": "Yangilik", "text": "Salom" } });
    assert_eq!(server.publish(&cookie, texts, None).await.status(), 201);
    let seen = json!({ "name": "news_seen", "detail": "1", "ago": 0 });
    let opened = json!({ "name": "news_opened", "detail": "1", "ago": 0 });
    let events = json!([opened, seen, seen]);
    assert_eq!(send(phone.clone(), events).await, 204);
    let old = json!([{ "name": "news_seen", "detail": "1", "ago": i32::MAX }]);
    assert_eq!(send(install('b', "ios", 3), old).await, 204);
    let post = &server.get("/api/admin/posts", &cookie).await[0];
    assert_eq!((&post["seen"], &post["opened"]), (&json!(2), &json!(1)));

    // Ro'yxatda yo'q narsa saqlanmaydi.
    let wrong = json!([{ "name": "username", "detail": "magnus", "ago": 0 }]);
    assert_eq!(send(phone.clone(), wrong).await, 422);
    let wrong = json!([{ "name": "section", "detail": "a b", "ago": 0 }]);
    assert_eq!(send(phone.clone(), wrong).await, 400);
    let many = vec![json!({ "name": "open", "ago": 0 }); 51];
    assert_eq!(send(phone.clone(), json!(many)).await, 400);
    let mut wrong = phone.clone();
    wrong["id"] = json!("magnus");
    assert_eq!(send(wrong, json!([])).await, 400);

    let stats = server.get("/api/admin/statistics?days=30", &cookie).await;
    assert_eq!(stats["active"], json!({ "day": 1, "week": 2, "month": 2 }));
    let daily = stats["daily"].as_array().unwrap();
    assert_eq!(daily.len(), 30);
    let users = |day: &Value| day["users"].as_i64().unwrap();
    assert_eq!(users(&daily[29]), 1);
    assert_eq!(users(&daily[27]), 1);
    assert_eq!(daily.iter().map(users).sum::<i64>(), 2);
    let left = stats["events"]
        .as_array()
        .unwrap()
        .iter()
        .find(|event| event["name"] == "lesson_left")
        .unwrap();
    assert_eq!(
        *left,
        json!({ "name": "lesson_left", "detail": "italian", "count": 2, "users": 1, "average": 4.0 })
    );
    let funnel = json!({ "opened": 2, "analysed": 1, "exercised": 0, "older": 0, "returned": 0 });
    assert_eq!(stats["funnel"], funnel);
    let ios = server
        .get("/api/admin/statistics?days=30&platform=ios", &cookie)
        .await;
    assert_eq!(ios["funnel"]["opened"], 1);
    assert_eq!(ios["installs"][0]["build"], 3);

    // Rozilik qaytarib olindi: undan hech narsa qolmaydi.
    let crash = json!({
        "install": phone, "os": "Android 15", "kind": "StateError",
        "message": "xato", "stack": "#0 a (package:patzer2gm/a.dart:1:2)",
    });
    assert_eq!(server.post("crashes", crash).await, 204);
    let forget = format!("/api/installs/{}", "a".repeat(32));
    assert_eq!(server.delete(&forget, "").await, 204);
    for table in ["events", "crash_reports"] {
        let query = format!("SELECT COUNT(*) FROM {table} WHERE install_id LIKE 'a%'");
        let (count,): (i64,) = sqlx::query_as(sqlx::AssertSqlSafe(query))
            .fetch_one(&db)
            .await
            .unwrap();
        assert_eq!(count, 0, "{table}");
    }

    // Eskirgani o'chadi, kunlik yig'indi qoladi.
    for query in [
        "UPDATE events SET at = now() - interval '91 days'",
        "UPDATE installs SET seen_at = now() - interval '91 days'",
    ] {
        sqlx::query(query).execute(&db).await.unwrap();
    }
    crate::telemetry::clean(&db).await.unwrap();
    let (installs, events, groups, days): (i64, i64, i64, i64) = sqlx::query_as(
        "SELECT (SELECT COUNT(*) FROM installs), (SELECT COUNT(*) FROM events),
                (SELECT COUNT(*) FROM crash_groups), (SELECT COUNT(*) FROM daily_stats)",
    )
    .fetch_one(&db)
    .await
    .unwrap();
    assert_eq!((installs, events, groups, days), (0, 0, 0, 2));
}

#[sqlx::test]
async fn tuzatilgan_xatolik_yangi_versiyada_qaytsa_ochiladi(db: PgPool) {
    let server = start(db).await;
    let cookie = server.cookie().await;
    let crash = |build: i32, line: i32| {
        let stack = format!("#0      Board.move (package:patzer2gm/board.dart:{line}:7)");
        let body = json!({
            "install": install('a', "ios", build), "os": "iOS 26.1", "kind": "RangeError",
            "message": format!("index {line}\nikkinchi qator"), "stack": stack,
        });
        server.post("crashes", body)
    };
    assert_eq!(crash(5, 10).await, 204);
    assert_eq!(crash(5, 20).await, 204);
    let groups = server.get("/api/admin/crashes", &cookie).await;
    assert_eq!(groups.as_array().unwrap().len(), 1);
    assert_eq!(groups[0]["title"], "RangeError: index 10");
    assert_eq!(
        (&groups[0]["count"], &groups[0]["users"]),
        (&json!(2), &json!(1))
    );
    assert_eq!(groups[0]["platforms"], json!(["ios"]));
    let id = groups[0]["id"].as_i64().unwrap();
    let reports = server
        .get(&format!("/api/admin/crashes/{id}"), &cookie)
        .await;
    assert_eq!(reports[0]["message"], "index 20\nikkinchi qator");

    let path = format!("crashes/{id}");
    let fixed = json!({ "fixed": true });
    assert_eq!(server.put(&path, "", fixed.clone()).await, 401);
    assert_eq!(server.put("crashes/99", &cookie, fixed.clone()).await, 404);
    assert_eq!(server.put(&path, &cookie, fixed).await, 204);
    let open = async || server.get("/api/admin/stats", &cookie).await["open_crashes"].clone();
    // Eski versiyadagilar hali yangilamagan, bu kutilgan hol.
    assert_eq!(crash(5, 10).await, 204);
    assert_eq!(open().await, 0);
    assert_eq!(crash(6, 11).await, 204);
    assert_eq!(open().await, 1);
}

#[sqlx::test]
async fn fikr_panelga_tushadi(db: PgPool) {
    let server = start(db).await;
    let cookie = server.cookie().await;
    let message = |text: &str| {
        json!({
            "kind": "idea", "text": text, "contact": " @ali ", "platform": "windows",
            "build": 4, "language": "ru", "os": "Windows 11",
        })
    };
    assert_eq!(server.post("feedback", message("  ")).await, 400);
    let long = "a".repeat(2001);
    assert_eq!(server.post("feedback", message(&long)).await, 400);
    assert_eq!(server.post("feedback", message(" Zo'r ilova ")).await, 204);

    let list = server.get("/api/admin/feedback", &cookie).await;
    assert_eq!(list[0]["text"], "Zo'r ilova");
    assert_eq!(list[0]["contact"], "@ali");
    assert_eq!(list[0]["done"], false);
    let stats = server.get("/api/admin/stats", &cookie).await;
    assert_eq!(stats["new_feedback"], 1);

    let path = format!("feedback/{}", list[0]["id"]);
    let mark = json!({ "done": true, "note": "Javob yozdim" });
    assert_eq!(server.put(&path, "", mark.clone()).await, 401);
    assert_eq!(server.put(&path, &cookie, mark).await, 204);
    let list = server.get("/api/admin/feedback", &cookie).await;
    assert_eq!(list[0]["note"], "Javob yozdim");
    let path = format!("/api/admin/{path}");
    assert_eq!(server.delete(&path, "").await, 401);
    assert_eq!(server.delete(&path, &cookie).await, 204);
    assert_eq!(server.get("/api/admin/feedback", &cookie).await, json!([]));
}

#[sqlx::test]
async fn darslar_chop_etiladi_va_qaytariladi(db: PgPool) {
    let server = start(db.clone()).await;
    let cookie = server.cookie().await;
    // Qayta ishga tushganda ikkinchi marta to'ldirilmaydi.
    crate::lessons::seed(&db).await.unwrap();
    crate::puzzles::seed(&db).await.unwrap();
    let latest = async || {
        let config = server.get("/api/config?platform=ios", "").await;
        config["content"]["lessons"].clone()
    };
    let first = latest().await;
    assert_eq!(
        (&first["version"], &first["format"]),
        (&json!(1), &json!(1))
    );
    let content = async |version: &Value| {
        let url = format!("{}/api/content/lessons/{version}", server.url);
        server.http.get(url).send().await.unwrap()
    };
    let body = content(&json!(1)).await.bytes().await.unwrap();
    assert_eq!(first["sha256"], auth::hex(&Sha256::digest(&body)));
    assert_eq!(content(&json!(9)).await.status(), 404);

    let list = async || server.get("/api/admin/lessons", &cookie).await;
    let before = list().await;
    let entries = before["lessons"].as_array().unwrap();
    for entry in entries {
        assert_eq!(
            (&entry["state"], &entry["missing"]),
            (&json!("same"), &json!([]))
        );
    }
    let publish = async || {
        let response = server
            .admin_post("lessons/publish", &cookie, json!({ "note": "Sinov" }))
            .await;
        (
            response.status().as_u16(),
            response.json::<Value>().await.unwrap(),
        )
    };
    assert_eq!(publish().await.0, 400);

    // Matn tahriri qoralamada qoladi, chop etilgach ilovaga chiqadi.
    let path = format!("lessons/{}", entries[0]["id"]);
    let mut lesson = entries[0]["lesson"].clone();
    lesson["why"]["uz"] = json!("Yangi sabab");
    lesson["moves"][0]["text"]["ru"] = json!(" ");
    let save = |lesson: &Value| json!({ "hidden": false, "lesson": lesson });
    assert_eq!(server.put(&path, "", save(&lesson)).await, 401);
    assert_eq!(server.put(&path, &cookie, save(&lesson)).await, 204);
    let now = list().await;
    assert_eq!(now["lessons"][0]["state"], "changed");
    assert_eq!(
        now["lessons"][0]["missing"],
        json!(["1. e4: ruscha matni yo'q"])
    );
    let (status, answer) = publish().await;
    assert_eq!(status, 400);
    assert!(answer["error"].as_str().unwrap().contains("chala"));
    lesson["moves"][0]["text"]["ru"] = json!("Ход в центр");
    assert_eq!(server.put(&path, &cookie, save(&lesson)).await, 204);
    assert_eq!(latest().await, first);
    assert_eq!(publish().await, (200, json!({ "version": 2 })));
    let second = latest().await;
    let published = content(&second["version"])
        .await
        .json::<Value>()
        .await
        .unwrap();
    assert_eq!(published["lessons"][0]["why"]["uz"], "Yangi sabab");

    // Noto'g'ri yurish, begona kalit va tur saqlanmaydi.
    let mut wrong = lesson.clone();
    wrong["moves"][0]["san"] = json!("e5");
    assert_eq!(server.put(&path, &cookie, save(&wrong)).await, 400);
    let mut wrong = lesson.clone();
    wrong["id"] = json!("boshqa");
    assert_eq!(server.put(&path, &cookie, save(&wrong)).await, 404);
    let again = server.admin_post("lessons", &cookie, save(&lesson)).await;
    assert_eq!(again.status(), 400);

    // Yangi dars, yashirish va tartib.
    let mut rule = entries.last().unwrap()["lesson"].clone();
    rule["id"] = json!("yangiQoida");
    let response = server.admin_post("lessons", &cookie, save(&rule)).await;
    assert_eq!(response.status(), 201);
    let hidden = json!({ "hidden": true, "lesson": lesson });
    assert_eq!(server.put(&path, &cookie, hidden).await, 204);
    let ids: Vec<_> = entries
        .iter()
        .rev()
        .map(|entry| entry["id"].clone())
        .collect();
    assert_eq!(server.put("lessons/order", &cookie, json!(ids)).await, 204);
    let gone = format!("/api/admin/lessons/{}", entries[1]["id"]);
    assert_eq!(server.delete(&gone, &cookie).await, 204);
    let now = list().await;
    assert_eq!(now["reordered"], true);
    assert_eq!(now["removed"], json!([entries[1]["lesson"]["name"]["uz"]]));
    let states: Vec<_> = now["lessons"]
        .as_array()
        .unwrap()
        .iter()
        .map(|entry| entry["state"].as_str().unwrap())
        .filter(|state| *state != "same")
        .collect();
    assert_eq!(states, ["removed", "new"]);
    assert_eq!(publish().await.0, 200);
    let published = content(&json!(3)).await.json::<Value>().await.unwrap();
    assert_eq!(
        published["lessons"].as_array().unwrap().len(),
        entries.len() - 1
    );

    // Orqaga qaytarish eski matnni yangi raqam bilan chiqaradi.
    let restore = "releases/lessons/1/restore";
    assert_eq!(
        server.admin_post(restore, "", json!({})).await.status(),
        401
    );
    assert_eq!(
        server
            .admin_post(restore, &cookie, json!({}))
            .await
            .status(),
        204
    );
    let last = latest().await;
    assert_eq!(last["version"], 4);
    assert_eq!(last["sha256"], first["sha256"]);
    let history = server.get("/api/admin/releases/lessons", &cookie).await;
    assert_eq!(history[0]["note"], "1-nashr qaytarildi");
    assert_eq!(history[1]["note"], "Sinov");
}

#[sqlx::test]
async fn boshqotirmalar_va_kun_boshqotirmasi(db: PgPool) {
    let server = start(db.clone()).await;
    let cookie = server.cookie().await;
    let daily = async || {
        let url = format!("{}/api/daily", server.url);
        let response = server.http.get(url).send().await.unwrap();
        response.json::<Value>().await.unwrap()
    };

    // Kecha, bugun va 14 kun oldinga. Qayta so'ralganda almashmaydi.
    let days = daily().await;
    assert_eq!(days.as_array().unwrap().len(), 16);
    assert_eq!(daily().await, days);
    let ids: std::collections::HashSet<_> = days
        .as_array()
        .unwrap()
        .iter()
        .map(|day| day["puzzle"]["id"].as_str().unwrap())
        .collect();
    assert_eq!(ids.len(), 16);

    let found = server
        .get("/api/admin/puzzles?theme=fork&min=1000&max=1200", &cookie)
        .await;
    let forks = found["puzzles"].as_array().unwrap();
    assert!(found["total"].as_u64().unwrap() as usize >= forks.len());
    for entry in forks {
        let puzzle = &entry["puzzle"];
        assert!(
            puzzle["themes"]
                .as_array()
                .unwrap()
                .contains(&json!("fork"))
        );
        assert!((1000..=1200).contains(&puzzle["rating"].as_i64().unwrap()));
    }

    // Kunni admin belgilaydi, bugungisini esa almashtirolmaydi.
    let fork = forks[0]["puzzle"]["id"].as_str().unwrap();
    let day = |index: usize| format!("daily/{}", days[index]["day"].as_str().unwrap());
    let choose = |id: Value| json!({ "puzzle": id });
    assert_eq!(server.put(&day(5), "", choose(json!(fork))).await, 401);
    assert_eq!(server.put(&day(5), &cookie, choose(json!(fork))).await, 204);
    assert_eq!(server.put(&day(1), &cookie, choose(json!(fork))).await, 400);
    assert_eq!(
        server.put("daily/kun", &cookie, choose(json!(fork))).await,
        400
    );
    assert_eq!(
        server.put(&day(6), &cookie, choose(json!("yoq"))).await,
        400
    );
    assert_eq!(daily().await[5]["puzzle"]["id"], fork);
    assert_eq!(server.put(&day(4), &cookie, choose(Value::Null)).await, 204);
    assert_eq!(daily().await.as_array().unwrap().len(), 16);

    // Izoh uchala tilda bo'lishi shart. Yashirilgani kundan ham tushadi.
    let path = format!("puzzles/{fork}");
    let text = |ru: &str| json!({ "uz": "Vilka", "ru": ru, "en": "Fork" });
    let save = |hidden: bool, why: Value| json!({ "hidden": hidden, "hint": null, "why": why });
    assert_eq!(server.put(&path, &cookie, save(false, text(""))).await, 400);
    assert_eq!(
        server.put(&path, &cookie, save(false, text("Вилка"))).await,
        204
    );
    let other = format!("puzzles/{}", forks[1]["puzzle"]["id"].as_str().unwrap());
    assert_eq!(
        server.put(&other, &cookie, save(true, Value::Null)).await,
        204
    );
    let changes = server.get("/api/admin/puzzles/changes", &cookie).await;
    assert_eq!(
        (&changes["added"], &changes["changed"], &changes["removed"]),
        (&json!(0), &json!(1), &json!(1))
    );
    let publish = async || {
        let body = json!({ "note": "" });
        let response = server.admin_post("puzzles/publish", &cookie, body).await;
        response.status().as_u16()
    };
    assert_eq!(publish().await, 200);
    assert_eq!(publish().await, 400);
    let url = format!("{}/api/content/puzzles/2", server.url);
    let published: Value = server
        .http
        .get(url)
        .send()
        .await
        .unwrap()
        .json()
        .await
        .unwrap();
    let puzzles = published["puzzles"].as_array().unwrap();
    assert_eq!(puzzles.len() as u64, changes["count"].as_u64().unwrap() - 1);
    let edited = puzzles.iter().find(|puzzle| puzzle["id"] == fork).unwrap();
    assert_eq!(edited["why"]["ru"], "Вилка");
    assert_eq!(
        server.put(&path, &cookie, save(true, Value::Null)).await,
        204
    );
    assert_ne!(daily().await[5]["puzzle"]["id"], fork);

    // CSV'dan faqat yaxshi, qoidali va yangilari olinadi.
    sqlx::query("TRUNCATE puzzles CASCADE")
        .execute(&db)
        .await
        .unwrap();
    let good = "6k1/5ppp/8/8/8/8/5PPP/R5K1 b - - 0 1,g8h8 a1a8,900,70,97,5000,backRankMate mateIn1 short,,";
    let csv = [
        "PuzzleId,FEN,Moves,Rating,RatingDeviation,Popularity,NbPlays,Themes,GameUrl,OpeningTags",
        &format!("yaxsh,{good}"),
        &format!("takro,{good}").replace("5000", "4000"),
        &format!("yomon,{good}").replace(",97,", ",60,"),
        &format!("xatoo,{good}")
            .replace("a1a8", "a1b8")
            .replace("5000", "9000"),
    ]
    .join("\n");
    crate::puzzles::import(&db, csv.as_bytes(), 1)
        .await
        .unwrap();
    crate::puzzles::import(&db, csv.as_bytes(), 1)
        .await
        .unwrap();
    let left: Vec<String> = sqlx::query_scalar("SELECT slug FROM puzzles")
        .fetch_all(&db)
        .await
        .unwrap();
    assert_eq!(left, ["yaxsh"]);
}
