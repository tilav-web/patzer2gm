# Serverga joylash

Backend, admin panel va saytni serverga qo'yish, yangilash va nosozlikni tuzatish tartibi. Kodning tuzilishi va kompyuterda ishga tushirish `README.md` da.

Repo ochiq: bu faylga IP manzil, parol, kalit va kalit fayllarining nomini yozmang. Quyidagi `SERVER` o'rniga server manzilini qo'ying.

## Tuzilishi

| Manzil | Nima ochiladi | Qayerdan |
|---|---|---|
| `api.patzer2gm.uz` | Ilova uchun API, faqat nginx'da sanab o'tilgan manzillar | `server` konteyneri |
| `admin.patzer2gm.uz` | Admin panel | `server` konteyneri |
| `patzer2gm.uz`, `www` | Sayt | `/opt/patzer2gm/site` papkasi, nginx o'zi beradi |

nginx HTTPS'ni qabul qilib, so'rovni `127.0.0.1:5000` ga uzatadi. Baza porti tashqariga ochilmagan.

| Serverdagi joy | Nima |
|---|---|
| `/opt/patzer2gm` | Repo nusxasi, `main` |
| `/opt/patzer2gm/server/.env` | Sozlamalar va baza paroli, git'da yo'q |
| `/opt/patzer2gm/server/secrets/` | Firebase va Apple kalitlari, git'da yo'q |
| `/opt/patzer2gm-backups` | Zaxira nusxalar |
| `/etc/nginx/sites-available/patzer2gm.uz` | nginx sozlamasi, HTTPS qismini certbot qo'shgan |
| Docker'dagi `patzer2gm_db` va `patzer2gm_data` | Baza va yuklangan rasmlar |

Serverda boshqa loyihalar ham ishlaydi. Shuning uchun `docker compose` buyrug'iga doim `-f server/compose.yml` ni qo'shing, umumiy tozalash buyruqlarini (`docker system prune` kabi) ishlatmang.

## Yangilash

GitHub Actions'dagi CI yashil bo'lgandan keyin boshlang. Paneldan post yuborilayotgan bo'lsa, tugashini kuting: server o'chsa, yuborish davom ettirilmaydi.

**1. Nima o'zgarishini ko'ring.**

```bash
ssh root@SERVER
cd /opt/patzer2gm
git status -sb
git fetch
git log --oneline HEAD..origin/main
git diff --stat HEAD origin/main -- server/migrations server/deploy server/.env.example
```

Oxirgi buyruq biror fayl ko'rsatsa:

- `server/migrations`: baza tuzilishi o'zgaradi, 2-qadamdagi alohida nusxa shart.
- `server/deploy/nginx.conf`: [nginx sozlamasi](#nginx-sozlamasi) bo'limiga qarang.
- `server/deploy/patzer2gm-backup.*`: 3-qadamdan keyin fayllarni `/etc/systemd/system/` ga qayta nusxalab, `systemctl daemon-reload` qiling.
- `server/.env.example`: yangi sozlamani serverdagi `.env` ga ham qo'shing.

**2. Zaxira nusxa oling.**

```bash
systemctl start patzer2gm-backup.service
cp /opt/patzer2gm-backups/$(date +%F).dump /opt/patzer2gm-backups/before-$(git rev-parse --short origin/main).dump.keep
git rev-parse --short HEAD   # orqaga qaytish uchun yozib qo'ying
```

`.keep` bilan tugagan fayllar o'zi o'chmaydi, keraksizini qo'lda o'chirasiz.

**3. Yangilang.**

```bash
git pull --ff-only
docker compose -f server/compose.yml up -d --build
```

Sayt `git pull` ning o'zi bilan yangilanadi. Yig'ish paytida eski server ishlab turadi, almashish payti API va panel 10 soniyadan sal ko'proq javob bermaydi. Migratsiyalar server yonganda o'zi bajariladi.

**4. Tekshiring.**

```bash
docker compose -f server/compose.yml ps
docker compose -f server/compose.yml logs --tail 50 server
curl -fsS "https://api.patzer2gm.uz/api/posts?language=uz"
curl -fsS "https://api.patzer2gm.uz/api/config?platform=android"
curl -fsS https://api.patzer2gm.uz/api/daily
curl -fsSI https://admin.patzer2gm.uz
curl -fsSI https://patzer2gm.uz
```

Jurnalda `Server ishlayapti` chiqishi, `db` esa `healthy` bo'lishi kerak. Keyin panelga kirib, bo'limlar ochilishini ko'ring.

Server ham, ilova ham o'zgargan bo'lsa, avval serverni yangilang. Foydalanuvchilarda eski versiyalar qoladi, API ular bilan ham ishlayverishi kerak.

## Orqaga qaytarish

**Yangi migratsiya bo'lmagan bo'lsa**, eski kodni yig'ish yetarli:

```bash
cd /opt/patzer2gm
git checkout ESKI_COMMIT
docker compose -f server/compose.yml up -d --build
```

**Migratsiya bo'lgan bo'lsa**, eski kod yangi baza bilan yonmaydi: server bazada o'zi bilmaydigan migratsiyani ko'rib to'xtaydi. Yangilashdan oldingi nusxani ham qaytarish kerak. Nusxadan keyin yozilgan hamma narsa (qurilmalar, postlar, fikrlar) yo'qoladi, shuning uchun ko'pincha xatoni tuzatib, yangi commit chiqargan yaxshi.

```bash
cd /opt/patzer2gm
systemctl start patzer2gm-backup.service   # hozirgi holat ham qolsin
git checkout ESKI_COMMIT
docker compose -f server/compose.yml stop server
docker compose -f server/compose.yml exec -T db dropdb -U patzer2gm --force patzer2gm
docker compose -f server/compose.yml exec -T db createdb -U patzer2gm patzer2gm
docker compose -f server/compose.yml exec -T db pg_restore -U patzer2gm -d patzer2gm --single-transaction < /opt/patzer2gm-backups/NUSXA.dump.keep
docker compose -f server/compose.yml up -d --build
```

Bu tartib hali amalda sinalmagan.

Xato tuzatilgach, `git switch main` qilib, odatdagidek yangilang.

## Zaxira nusxa

Har kuni 03:20 da `patzer2gm-backup.timer` baza (`KUN.dump`) va rasmlarni (`KUN.images.tar`) saqlaydi, har biridan oxirgi 14 tasi qoladi.

```bash
systemctl list-timers patzer2gm-backup.timer
journalctl -u patzer2gm-backup.service -n 20
ls -lh /opt/patzer2gm-backups
```

Nusxalar serverning o'z diskida turadi: disk buzilsa, ular ham yo'qoladi. Vaqti-vaqti bilan boshqa joyga ko'chiring. Ichida foydalanuvchilar qoldirgan aloqa ma'lumotlari bor, ochiq joyga qo'ymang.

```bash
scp "root@SERVER:/opt/patzer2gm-backups/KUN.*" .
```

`.env` va `secrets/` bu nusxalarga kirmaydi, ularni alohida xavfsiz joyda saqlang.

### Tiklash

Baza tuzilishi o'zgarmagan bo'lsa. Hozirgi ma'lumot nusxadagisi bilan almashadi:

```bash
cd /opt/patzer2gm/server
docker compose stop server
docker compose exec -T db pg_restore -U patzer2gm -d patzer2gm --clean --if-exists --single-transaction < /opt/patzer2gm-backups/KUN.dump
docker compose start server
docker compose exec -T server tar -C /data -xf - < /opt/patzer2gm-backups/KUN.images.tar
```

Nusxa eski migratsiyadagi bazadan olingan bo'lsa, [Orqaga qaytarish](#orqaga-qaytarish) dagi `dropdb` va `createdb` yo'lidan foydalaning.

## nginx sozlamasi

Serverdagi faylda certbot qo'shgan HTTPS qatorlari bor. `server/deploy/nginx.conf` ni uning ustiga nusxalamang, sayt HTTPS'siz qoladi. Repodagi o'zgarishni serverdagi faylga qo'lda kiriting:

```bash
cp /etc/nginx/sites-available/patzer2gm.uz /opt/patzer2gm-backups/nginx-before-$(date +%F).conf
diff server/deploy/nginx.conf /etc/nginx/sites-available/patzer2gm.uz
nano /etc/nginx/sites-available/patzer2gm.uz
nginx -t && systemctl reload nginx
```

`diff` da faqat certbot qatorlari qolishi kerak. API'ga yangi manzil qo'shilsa, u `api.patzer2gm.uz` blokiga ham yozilishi shart, aks holda ilova 404 oladi.

Sertifikatni certbot o'zi yangilaydi. Tekshirish: `certbot certificates` va `certbot renew --dry-run`.

## Admin va kalitlar

Admin qo'shish yoki unutilgan parolni almashtirish (kamida 12 belgi, hamma joydagi sessiyalar yopiladi):

```bash
docker compose -f server/compose.yml exec server server add-admin LOGIN
```

`.env` yoki kalit o'zgarsa, konteynerni qayta yarating, `restart` yangi `.env` ni o'qimaydi:

```bash
docker compose -f server/compose.yml up -d --force-recreate server
```

- Kalit fayllarini konteynerdagi foydalanuvchi o'qiy olishi kerak: `chown -R 10001:10001 server/secrets`, papka `700`, fayllar `400`.
- TestFlight va App Store uchun `APNS_SANDBOX=false`. Bu noto'g'ri bo'lsa, Apple tokenlarni rad etadi va server iPhone'larni ro'yxatdan o'chiradi. Ular ilova keyingi safar ochilganda qayta qo'shiladi.
- `POSTGRES_PASSWORD` faqat baza birinchi yaratilganda o'rnatiladi. Keyin almashtirish uchun avval bazaning o'zida `ALTER USER` qiling, so'ng `.env` ni o'zgartiring.

## Ilovani serverga ulash

Ilova server manzilini yig'ish paytida oladi. GitHub'da `SERVER_URL` bo'lmasa, yangiliklar, bildirishnoma, masofaviy sozlamalar va statistika o'chiq bo'ladi.

1. Do'konlardagi "qanday ma'lumot yig'iladi" shakllari `PRIVACY.md` ga mosligini tekshiring.
2. `gh variable set SERVER_URL --body https://api.patzer2gm.uz`
3. Actions'da TestFlight, Google Play va Windows ishlarini qo'lda ishga tushiring. Oldin yig'ilgan versiyalarga bu ta'sir qilmaydi.
4. Haqiqiy telefonda ilovani ochib, bildirishnomaga ruxsat bering. Panelda qurilmalar soni oshishi kerak.
5. Panelda sinov posti yozing. U hamma qurilmaga boradi, shuning uchun buni foydalanuvchilar ko'paymasdan qiling.

Android uchun `FIREBASE_*` qiymatlari ham GitHub'da Settings → Variables'da turadi.

## Nosozliklar

| Belgi | Nimaga qarash kerak |
|---|---|
| API yoki panelda 502 | Server konteyneri o'chgan: `ps` va `logs server` |
| `Bazaga ulanib bo'lmadi` | `db` `healthy` emasmi, `.env` dagi parol bazadagidan farq qiladimi |
| `... o'qilmadi` | `secrets/` dagi fayl yo'li yoki ruxsati |
| Ilova 404 oladi, konteynerda manzil bor | Manzil nginx'ning `api` blokiga yozilmagan |
| 503, konteyner ishlab turibdi | nginx'dagi so'rovlar chegarasi (`limit_req`) |
| Post yuborildi, "bormadi" soni katta | Jurnalda `FCM` yoki `APNs` qatorlari |
| `APNs 403` | `APNS_KEY_ID`, `APNS_TEAM_ID` yoki kalit fayli |
| Diskda joy kam | `df -h`, `docker system df`. Yig'ish keshi hamma loyihalarniki: `docker builder prune` keyingi yig'ishlarni sekinlashtiradi, ma'lumotga tegmaydi |

## Yangi serverga o'rnatish

Kerak: Ubuntu, Docker va Compose, nginx, certbot (nginx plagini bilan), git. To'rtta nom (`patzer2gm.uz`, `www`, `api`, `admin`) DNS'da shu serverga qaragan, 80 va 443 portlar ochiq bo'lsin.

```bash
git clone https://github.com/tilav-web/patzer2gm.git /opt/patzer2gm
cd /opt/patzer2gm
install -m 600 server/.env.example server/.env
install -d -m 700 server/secrets
openssl rand -hex 24   # POSTGRES_PASSWORD uchun
nano server/.env
```

`.env` da quyidagilarni to'ldiring. `LISTEN`, `DATABASE_URL`, `DATA_DIR` va `ADMIN_DIR` ni `compose.yml` o'zi beradi.

- `POSTGRES_PASSWORD`
- `PUBLIC_URL=https://api.patzer2gm.uz`
- `FCM_ACCOUNT_FILE=/secrets/...` va `APNS_KEY_FILE=/secrets/...`: konteyner ichidagi yo'l
- `APNS_KEY_ID`, `APNS_TEAM_ID`, `APNS_TOPIC`, `APNS_SANDBOX=false`

Kalit fayllarini `server/secrets/` ga ko'chirib, davom eting:

```bash
chown -R 10001:10001 server/secrets && chmod 400 server/secrets/*
docker compose -f server/compose.yml up -d --build
docker compose -f server/compose.yml exec server server add-admin LOGIN

cp server/deploy/nginx.conf /etc/nginx/sites-available/patzer2gm.uz
ln -s /etc/nginx/sites-available/patzer2gm.uz /etc/nginx/sites-enabled/
nginx -t && systemctl reload nginx
certbot --nginx -d patzer2gm.uz -d www.patzer2gm.uz -d api.patzer2gm.uz -d admin.patzer2gm.uz

cp server/deploy/patzer2gm-backup.* /etc/systemd/system/
systemctl daemon-reload && systemctl enable --now patzer2gm-backup.timer
systemctl start patzer2gm-backup.service
```

Eski serverdan ko'chayotgan bo'lsangiz, ma'lumotni [Orqaga qaytarish](#orqaga-qaytarish) dagi `dropdb`, `createdb` va `pg_restore` bilan, rasmlarni [Tiklash](#tiklash) dagi `tar` bilan o'tkazing. Oxirida "Yangilash" dagi 4-qadam bilan tekshiring.
