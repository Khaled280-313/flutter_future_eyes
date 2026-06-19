/// جميع النصوص العربية المركزية للتطبيق
/// Centralized Arabic strings for the entire app
class AppStrings {
  AppStrings._();

  // ─── App General ───
  static const String appName = 'عيون المستقبل';
  static const String appDescription = 'النظارة الذكية للمكفوفين';

  // ─── Navigation ───
  static const String swipeToNavigate = 'مرر للتنقل بين الشاشات';
  static const String doubleTapToActivate = 'انقر مرتين للتفعيل';

  // ─── Registration Screen ───
  static const String registrationTitle = 'التسجيل';
  static const String registrationWelcome =
      'مرحباً بك في تطبيق عيون المستقبل. يرجى إدخال اسمك ورقم الطوارئ';
  static const String nameLabel = 'الاسم الكامل';
  static const String nameHint = 'أدخل اسمك هنا';
  static const String nameSemantic = 'حقل إدخال الاسم الكامل';
  static const String emergencyNumberLabel = 'رقم الطوارئ';
  static const String emergencyNumberHint = 'أدخل رقم الطوارئ';
  static const String emergencyNumberSemantic = 'حقل إدخال رقم هاتف الطوارئ';
  static const String submitButton = 'تسجيل';
  static const String submitSemantic = 'زر التسجيل. انقر مرتين للتسجيل';
  static const String registrationSuccess = 'تم التسجيل بنجاح! مرحباً';
  static const String registrationError = 'حدث خطأ. يرجى المحاولة مرة أخرى';
  static const String nameRequired = 'يرجى إدخال الاسم';
  static const String numberRequired = 'يرجى إدخال رقم الطوارئ';

  // ─── Glasses Settings Screen ───
  static const String settingsTitle = 'إعدادات النظارة';
  static const String settingsWelcome =
      'إعدادات النظارة. اختر طريقة الاتصال. انقر مرتين للاتصال';
  static const String connectBluetooth = 'الاتصال بالبلوتوث';
  static const String bluetoothSemantic =
      'زر الاتصال بالبلوتوث. انقر مرتين للاتصال بالنظارة عبر البلوتوث';
  static const String connectWifi = 'الاتصال بالواي فاي';
  static const String wifiSemantic =
      'زر الاتصال بالواي فاي. انقر مرتين للاتصال بالنظارة عبر الواي فاي';
  static const String connecting = 'جارٍ الاتصال...';
  static const String connected = 'تم الاتصال بنجاح';
  static const String disconnected = 'غير متصل';
  static const String connectionFailed = 'فشل الاتصال. حاول مرة أخرى';

  // ─── Camera Screen ───
  static const String cameraTitle = 'الكاميرا';
  static const String cameraReady =
      'الكاميرا جاهزة. انقر مرتين في أي مكان على الشاشة لقراءة النص';
  static const String cameraProcessing = 'جارٍ قراءة النص...';
  static const String textFound = 'النص المكتشف هو: ';
  static const String noTextFound = 'لم يتم العثور على نص. حاول مرة أخرى';
  static const String cameraError = 'حدث خطأ في الكاميرا';
  static const String cameraSemantic =
      'شاشة الكاميرا. انقر مرتين لالتقاط صورة وقراءة النص';
  static const String tapConfirm = 'تم استلام الأمر';

  // ─── Home / Navigation ───
  static const String homeWelcome =
      'مرحباً. مرر يميناً أو يساراً للتنقل بين الشاشات';
  static const String goToCamera = 'الذهاب للكاميرا';
  static const String goToSettings = 'الذهاب للإعدادات';
  static const String goToRegistration = 'الذهاب للتسجيل';
}
