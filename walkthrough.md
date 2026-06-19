# Future Eyes — Walkthrough

## ملخص المشروع

تطبيق **عيون المستقبل** — تطبيق Flutter كامل لنظارة ذكية مخصصة للمكفوفين وذوي الإعاقة البصرية.

---

## الهيكل المنشأ (26 ملف Dart)

```
lib/
├── main.dart                          ← نقطة الدخول
├── app.dart                           ← MaterialApp + التوجيه
├── core/
│   ├── theme/app_theme.dart           ← سمة أبيض وأسود
│   ├── services/tts_service.dart      ← التحدث الصوتي (عربي/إنجليزي)
│   ├── services/haptic_service.dart   ← الاهتزاز
│   ├── constants/app_strings.dart     ← النصوص العربية
│   └── accessibility/a11y_wrapper.dart ← أدوات Semantics
├── shared/widgets/
│   ├── giant_button.dart              ← زر عملاق (120px+)
│   ├── accessible_text_field.dart     ← حقل إدخال كبير
│   └── screen_wrapper.dart            ← غلاف الشاشة + TTS تلقائي
└── features/
    ├── registration/                  ← التسجيل (BLoC + Screen)
    ├── glasses_settings/              ← إعدادات النظارة (BLoC + Screen)
    └── camera/                        ← الكاميرا + ML Kit (BLoC + Screen)
```

---

## التغييرات والحلول المنجزة

### 1. إصلاح مشاكل التحليل الإستاتيكي (Static Analysis Fixes)
تم حل المشاكل الخمس بالكامل:
- **تحذير الكود غير الفعال (Dead Code)** في [haptic_service.dart](file:///home/al_maysari/projects/flutter_future_eyes/lib/core/services/haptic_service.dart): تم الاستغناء عن عامل الدمج الافتراضي `?? false` لأن الدالة `Vibration.hasVibrator()` ترجع قيمة `bool` غير قابلة لأن تكون فارغة (Non-nullable) في الإصدار الحالي.
- **خطأ ثابت التعرف على النص** في [text_recognition_service.dart](file:///home/al_maysari/projects/flutter_future_eyes/lib/features/camera/domain/services/text_recognition_service.dart): تم تبسيط الإعداد باستخدام الباني الافتراضي لـ `TextRecognizer` للتعرف التلقائي على النصوص دون تقييد.
- **تحذير استخدام `BuildContext` عبر العمليات غير المتزامنة** في [registration_screen.dart](file:///home/al_maysari/projects/flutter_future_eyes/lib/features/registration/presentation/screens/registration_screen.dart): تم استخدام التحقق الحديث من `context.mounted` لضمان أمان استخدام السياق بعد التأخير الزمني (Async gap).
- **خطأ ملف الاختبار** في [widget_test.dart](file:///home/al_maysari/projects/flutter_future_eyes/test/widget_test.dart): تم إعادة كتابة الاختبار بالكامل ليتحقق من بناء شاشة التسجيل في تطبيق `FutureEyesApp` بدلاً من تطبيق `MyApp` الافتراضي، مع توفير محاكاة لـ `SharedPreferences`.

---

## كيفية التشغيل

```bash
cd /home/al_maysari/projects/flutter_future_eyes
flutter pub get
flutter analyze
flutter run
```

---

## إمكانية الوصول المطبقة

| الميزة | طريقة التطبيق |
|---|---|
| **TTS تلقائي** | كل شاشة تقرأ وصفها فور الفتح |
| **Semantics** | استخدام دقيق لـ `A11ySemantics` لتوصيف الحقول والأزرار وقيم الإدخال |
| **أزرار عملاقة** | ارتفاع لا يقل عن 120px ومساحة لمس واسعة جداً |
| **تباين عالي** | تصميم ثنائي اللون (أبيض وأسود) بالكامل |
| **إيماءات** | Double Tap لالتقاط الصورة، التمرير للتنقل |
| **اهتزاز** | اهتزازات مميزة عند استلام الأوامر، والنجاح، والخطأ |
| **Live Regions** | تحديثات الحالة للمكفوفين بشكل مباشر |
