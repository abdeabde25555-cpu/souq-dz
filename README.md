# سوق DZ 🇩🇿

تطبيق Flutter عربي (RTL) لمنصة جزائرية للإعلانات المبوبة والبيع والشراء والخدمات.

## ما يتضمنه المستودع

- تطبيق Flutter منظم كبداية قابلة للتوسعة.
- واجهة عربية للبحث والتصنيفات والولايات والإعلانات.
- تفاصيل الإعلان ونموذج نشر الإعلان وتسجيل الحساب.
- مخطط Supabase/PostgreSQL للحسابات والإعلانات والطلبات والمحادثات والرسائل والمفضلة والبلاغات والتنبيهات والإدارة.
- سياسات Row Level Security لحماية بيانات الحسابات والطلبات والمحادثات.
- تخزين صور الإعلانات بسياسات تمنع المستخدم من الكتابة داخل مجلد مستخدم آخر.
- إعداد GitHub Actions للتحقق من تنسيق وتحليل Flutter وبناء Android عند توفر Flutter SDK على GitHub runner.

## متطلبات التشغيل

- Flutter SDK 3.3 أو أحدث (يفضل أحدث إصدار مستقر).
- Android Studio أو VS Code مع إضافات Flutter/Dart.
- مشروع Supabase خاص بالتطبيق.

## إعداد Supabase

1. أنشئ مشروعًا جديدًا في Supabase.
2. افتح SQL Editor وشغّل كامل `supabase/schema.sql`.
3. من Authentication اضبط مزود البريد الإلكتروني وسياسة تأكيد البريد المناسبة.
4. انسخ Project URL و anon/publishable key.
5. لا تستخدم `service_role` داخل تطبيق الهاتف مطلقًا.

## تشغيل Flutter

```bash
flutter create --platforms=android .
flutter pub get
flutter run \
  --dart-define=SUPABASE_URL=https://YOUR_PROJECT.supabase.co \
  --dart-define=SUPABASE_ANON_KEY=YOUR_SUPABASE_ANON_KEY
```

## بناء APK

```bash
flutter build apk --release \
  --dart-define=SUPABASE_URL=https://YOUR_PROJECT.supabase.co \
  --dart-define=SUPABASE_ANON_KEY=YOUR_SUPABASE_ANON_KEY
```

سيكون الملف عادة في `build/app/outputs/flutter-apk/app-release.apk`.

## تفعيل الإدارة

بعد إنشاء حساب المالك من التطبيق، انسخ UUID من Supabase Authentication ثم نفّذ في SQL Editor:

```sql
insert into public.admin_users(user_id) values ('YOUR-AUTH-USER-UUID');
```

لا توجد كلمة مرور مدير ثابتة داخل الكود.

## سياسة الإطلاق والسلامة

- الدفع عند الاستلام أو الاتفاق المباشر في المرحلة الأولى؛ لا توجد محفظة تحتفظ بأموال المستخدمين.
- لا تعرض عنوان المنزل الكامل للعامة. يكفي الولاية والبلدية/منطقة عامة.
- أضف آلية دعم ومراجعة البلاغات قبل فتح التسجيل للعامة.
- اختبر سياسات RLS بحسابين مختلفين قبل الإنتاج.
- لا ترفع أسرار الخدمات أو ملفات `.env` إلى GitHub.

## الحالة الحالية

هذه نسخة تطويرية أولية وليست إصدارًا إنتاجيًا معتمدًا. يلزم استكمال وربط الشاشات التشغيلية بالـ backend، اختبار تدفقات الطلب والمراسلة والبلاغات، اختبار RLS على مشروع Supabase فعلي، ثم بناء APK وتوقيعه. لا تدّعي هذه النسخة أن هذه الاختبارات تمت قبل تنفيذها.
