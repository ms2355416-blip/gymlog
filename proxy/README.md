# Proxy لـ FatSecret (اختياري)

FatSecret يمنع الطلبات من أي IP غير مسجّل في حسابك، وتوكن OAuth لازم يتطلب من سيرفر.
لذلك لازم الـ Proxy يشتغل على استضافة **بعنوان IP ثابت** (VPS صغير مثلًا) وتسجّل الـ IP ده في
FatSecret ← Manage API Keys. خدمات زي Cloudflare Workers / Vercel عناوينها متغيرة فلن تناسب.

تشغيل:

    FATSECRET_CLIENT_ID=... FATSECRET_CLIENT_SECRET=... APP_TOKEN=كلمة-سر-عشوائية node server.js

بناء التطبيق مع الـ Proxy (بدون أي مفتاح FatSecret داخل التطبيق):

    flutter build apk --dart-define=PROXY_URL=https://your-host --dart-define=PROXY_TOKEN=كلمة-سر-عشوائية

بدون PROXY_URL التطبيق يعمل عادي (محلي + Open Food Facts) ويخفي زر FatSecret.
الباركود في FatSecret يحتاج Premier؛ الـ Proxy يرد 501 والتطبيق يتجاوزه تلقائيًا.
