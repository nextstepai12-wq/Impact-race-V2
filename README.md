# سباق الأثر | NextStep AI — دليل النشر

## محتويات المجلد
- `index.html` — الموقع كاملًا (كل الصفحات)
- `setup.sql` — قاعدة البيانات (كل عناصرها بالبادئة `ir_`)
- `assets/` — `logo.png` و `founder.jpg` و `poster.jpg` و `card-template.jpg` (قالب البطاقة المعتمد)
- `.nojekyll` — لازم يبقى مع الملفات على GitHub Pages

## 1) Supabase
1. SQL Editor ← الصق `setup.sql` ← Run. (آمن لإعادة التشغيل، ولا يلمس جداولك القديمة.)
2. Authentication ← Providers ← Email ← أوقف "Confirm email".
3. سجّل حسابك من الموقع، ثم شغّل:
   `update ir_profiles set role='admin' where email='بريدك';`

## 2) GitHub Pages
1. أنشئ Repository جديدًا (مثلًا `impact-race`) وارفع كل محتويات المجلد (بما فيها `assets` و `.nojekyll`).
2. Settings ← Pages ← Source: Deploy from a branch ← `main` / root.
3. الرابط: `https://USERNAME.github.io/impact-race/`

## 3) من صفحة الإدارة (`#/admin`)
- ضع تاريخ البداية والمدة، ورابط مجتمع WhatsApp. رابط صفحة LinkedIn مضبوط افتراضيًا على صفحة المنصة.
- أضف الإنجازات واعتمدها، وصدّر CSV.

## ملاحظات
- بعد معرفة رابط الموقع النهائي، غيّر `og:image` في `index.html` إلى رابط مطلق، مثل `https://USERNAME.github.io/impact-race/assets/poster.jpg`، لتظهر صورة الملصق عند مشاركة الرابط على LinkedIn وWhatsApp.
- رابط مجتمع WhatsApp ورابط LinkedIn مضبوطان افتراضيًا، ويمكن تغييرهما من صفحة الإدارة.
- الجلسة معزولة بمفتاح `ir-auth` فلا تتداخل مع مواقعك الأخرى على نفس النطاق.
- لا يوجد Trigger على `auth.users`؛ الانضمام يتم بعد الموافقة على الشروط.
