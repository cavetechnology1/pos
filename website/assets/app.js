(() => {
  /* ─────────────────────────────────────────────────────
     Translation dictionary  (EN / AR)
  ───────────────────────────────────────────────────── */
  const T = {
    en: {
      /* nav */
      'nav.downloads': 'Download',
      'nav.support': 'Support',
      'nav.privacy': 'Privacy',
      'nav.terms': 'Terms',

      /* brand */
      'brand.name': 'Cave POS',
      'brand.cave': 'Cave',
      'brand.poweredBy': 'Powered by',

      /* footer */
      'footer.rights': 'Cave. All rights reserved.',

      /* ── Meta titles & descriptions ── */
      'index.meta_title': 'Cave POS — Offline Desktop Point of Sale',
      'index.meta_desc':
        'Cave POS is an offline-first point-of-sale app for shops on macOS and Windows. Fast checkout, barcode support, customer balances and local data. Free to start.',
      'dl.meta_title': 'Download Cave POS for macOS and Windows',
      'dl.meta_desc':
        'Download Cave POS for macOS or Windows. A free offline point-of-sale app for shops, with fast checkout, barcode support and local backups. Linux is coming soon.',
      'sup.meta_title': 'Cave POS Support: Troubleshooting, Updates and Contact',
      'sup.meta_desc':
        'Get technical support for Cave POS Desktop. Troubleshooting steps, common actions, update instructions, and contact information.',
      'priv.meta_title': 'Privacy Policy | Cave POS',
      'priv.meta_desc':
        'Privacy policy for Cave POS Desktop. Learn how your business data is stored locally and what data we process.',
      'terms.meta_title': 'Terms of Service | Cave POS',
      'terms.meta_desc':
        'Terms of service for Cave POS Desktop. Understand your rights, license, and responsibilities when using Cave POS.',

      /* index – hero */
      'index.eyebrow': 'Offline Desktop Point of Sale',
      'index.beta_tag': 'Public Beta',
      'index.h1': 'Fast checkout, reliable local data, simple operations.',
      'index.lead':
        'Cave POS Desktop is built for real shops that need speed and stability — even when internet is unstable.',
      'index.btn_download': 'Download Beta',
      'index.btn_support': 'Support & Docs',
      'index.version_loading': 'Latest release: Loading…',

      /* index – feature card */
      'index.features_title': 'What you get',
      'index.f1': 'POS + Barcode workflow',
      'index.f2': 'Products, stock, categories',
      'index.f3': 'Customers and due payments',
      'index.f4': 'Multi-currency display support',
      'index.f5': 'Daily backup and restore tools',
      'index.f6': 'Owner recovery key and role-based users',

      /* index – platforms */
      'index.platforms_title': 'Platforms',
      'index.macos': 'macOS',
      'index.macos_desc': 'Optimized desktop build for Apple Silicon and Intel hardware.',
      'index.windows': 'Windows',
      'index.windows_desc': 'Installer-based distribution for store PCs and workstations.',
      'index.linux': 'Linux',
      'index.linux_desc': 'Bundle-friendly packaging for Linux desktop environments.',

      /* index – updates */
      'index.update_title': 'Always up to date',
      'index.update_before': 'The app checks',
      'index.update_after':
        'for the newest version and opens your download URL when an update is available — no manual checking required.',

      /* downloads */
      'dl.h1': 'Downloads',
      'dl.lead': 'Use the links below to download the latest release for your platform.',
      'dl.beta_note':
        'This is a public beta release. Please report any issues to info@cave.technology.',
      'dl.macos': 'macOS',
      'dl.macos_desc': 'Apple Silicon and Intel universal build (macOS 12 or later). Open the disk image and drag Cave POS to Applications. The beta is not signed by Apple yet: the first time, right-click the app and choose Open.',
      'dl.macos_btn': 'Download for macOS',
      'dl.macos_warning': 'Manual beta: this app is ad hoc signed and is not notarized by Apple. macOS may warn or block it. Existing users will not receive an automatic update notification for this release.',
      'dl.windows': 'Windows',
      'dl.windows_desc': 'Windows 10/11 (64-bit) installer. The beta is not code-signed yet: if SmartScreen appears, choose More info, then Run anyway.',
      'dl.windows_btn': 'Download for Windows',
      'dl.linux': 'Linux',
      'dl.linux_desc': 'Release bundle for Linux desktop environments.',
      'dl.linux_soon': 'Coming Soon',
      'index.linux_soon': 'Coming Soon',
      'dl.feed_title': 'Release feed for in-app update checker',
      'dl.feed_desc': 'current update manifest',

      /* support */
      'sup.h1': 'Support',
      'sup.intro': 'For technical help, email',
      'sup.before_title': 'Before contacting support',
      'sup.b1': 'Create a manual backup from Settings > Backup & Restore.',
      'sup.b2': 'Capture the app version from the login or settings footer.',
      'sup.b3': 'Note your OS version and the exact steps to reproduce the issue.',
      'sup.common_title': 'Common actions',
      'sup.c1': 'Check for updates from Settings > Others > Check for Updates.',
      'sup.c2': 'Use the Owner Recovery Key flow when credentials are lost.',
      'sup.c3': 'Verify printer fallback output if a thermal printer is unavailable.',
      'sup.notes_title': 'Release notes',
      'sup.notes_desc':
        'Latest release notes are published in the update manifest and on the GitHub release page.',
      'sup.open_manifest': 'Open latest.json',

      /* privacy */
      'priv.h1': 'Privacy Policy',
      'priv.updated': 'Last updated: 2026-02-16',
      'priv.intro':
        'Cave POS Desktop is an offline-first application. Your business data is stored locally on your own device, and you control backups and restores.',
      'priv.data_title': 'Data we process',
      'priv.d1': 'Products, customers, and sales data entered by your team.',
      'priv.d2': 'User account information for access control inside your local app.',
      'priv.d3':
        'Operational settings such as backup preferences and receipt configuration.',
      'priv.sharing_title': 'Data sharing',
      'priv.sharing_desc':
        'The app does not require cloud sync to operate. If you export, back up, print, or share files, those actions are controlled entirely by you.',
      'priv.security_title': 'Security',
      'priv.s1': 'Use strong owner credentials and rotate passwords regularly.',
      'priv.s2': 'Store recovery keys offline in a secure location.',
      'priv.s3':
        'Keep encrypted backups and protect host machines with OS-level security.',
      'priv.contact_title': 'Contact',
      'priv.contact_text': 'For privacy questions, contact:',

      /* terms */
      'terms.h1': 'Terms of Service',
      'terms.updated': 'Last updated: 2026-02-16',
      'terms.use_title': 'Use of software',
      'terms.use_desc':
        'Cave POS Desktop is provided for lawful business operations. You are responsible for your data, regulatory compliance, and deployment environment.',
      'terms.license_title': 'License',
      'terms.license_desc':
        'Unless stated otherwise in a separate agreement, the software is provided under a proprietary license and may not be redistributed, reverse engineered, or resold without written permission from Cave.',
      'terms.support_title': 'Support and updates',
      'terms.support_desc':
        'Update availability and support response times may vary based on your plan or agreement with Cave.',
      'terms.disclaimer_title': 'Disclaimer',
      'terms.disclaimer_desc':
        'The software is provided "as is" without warranties of uninterrupted operation. Maintain regular backups and test upgrades before production rollout.',
      'terms.liability_title': 'Liability',
      'terms.liability_desc':
        'To the maximum extent permitted by law, Cave is not liable for indirect or consequential losses arising from use of the software.',
      'terms.contact_title': 'Contact',
      'terms.contact_text': 'For legal inquiries, contact:',
    },

    ar: {
      /* nav */
      'nav.downloads': 'تنزيل',
      'nav.support': 'الدعم',
      'nav.privacy': 'الخصوصية',
      'nav.terms': 'الشروط',

      /* brand */
      'brand.name': 'نقطة مبيع كهف',
      'brand.cave': 'كهف',
      'brand.poweredBy': 'مدعوم من',

      /* footer */
      'footer.rights': 'كهف. جميع الحقوق محفوظة.',

      /* ── Meta titles & descriptions ── */
      'index.meta_title': 'نقطة مبيع كهف — نقطة مبيع مكتبية بدون إنترنت',
      'index.meta_desc':
        'نقطة مبيع كهف هي تطبيق نقطة مبيع يعمل بدون إنترنت للمحلات على macOS وWindows. دفع سريع ودعم الباركود وأرصدة الزبائن وبيانات محلية. مجاني للبدء.',
      'dl.meta_title': 'تنزيل نقطة مبيع كهف لنظامي macOS وWindows',
      'dl.meta_desc':
        'حمّل نقطة مبيع كهف لنظامي macOS وWindows. تطبيق نقطة مبيع مجاني يعمل بدون إنترنت للمحلات، مع دفع سريع ودعم الباركود ونسخ احتياطية محلية. Linux قريباً.',
      'sup.meta_title': 'دعم نقطة مبيع كهف: استكشاف الأخطاء والتحديثات والتواصل',
      'sup.meta_desc':
        'احصل على الدعم التقني لنقطة مبيع كهف المكتبية. خطوات استكشاف الأخطاء والإجراءات الشائعة وتعليمات التحديث ومعلومات التواصل.',
      'priv.meta_title': 'سياسة الخصوصية | نقطة مبيع كهف',
      'priv.meta_desc':
        'سياسة الخصوصية لنقطة مبيع كهف المكتبية. تعرّف على كيفية تخزين بيانات عملك محلياً والبيانات التي نعالجها.',
      'terms.meta_title': 'شروط الخدمة | نقطة مبيع كهف',
      'terms.meta_desc':
        'شروط الخدمة لنقطة مبيع كهف المكتبية. افهم حقوقك وترخيصك ومسؤولياتك عند استخدام نقطة مبيع كهف.',

      /* index – hero */
      'index.eyebrow': 'نقاط بيع مكتبية بدون إنترنت',
      'index.beta_tag': 'نسخة تجريبية عامة',
      'index.h1': 'دفع سريع، بيانات محلية موثوقة، عمليات بسيطة.',
      'index.lead':
        'نقطة مبيع كهف المكتبية مصمم للمحلات الحقيقية التي تحتاج إلى السرعة والاستقرار — حتى عند انقطاع الإنترنت.',
      'index.btn_download': 'تحميل النسخة التجريبية',
      'index.btn_support': 'الدعم والوثائق',
      'index.version_loading': 'أحدث إصدار: جارٍ التحميل…',

      /* index – feature card */
      'index.features_title': 'ما ستحصل عليه',
      'index.f1': 'سير عمل نقاط البيع والباركود',
      'index.f2': 'المنتجات والمخزون والفئات',
      'index.f3': 'الزبائن والمدفوعات المستحقة',
      'index.f4': 'دعم عرض متعدد العملات',
      'index.f5': 'أدوات النسخ الاحتياطي اليومي والاستعادة',
      'index.f6': 'مفتاح استرداد المالك وإدارة المستخدمين',

      /* index – platforms */
      'index.platforms_title': 'المنصات',
      'index.macos': 'macOS',
      'index.macos_desc': 'بناء مكتبي محسّن لأجهزة Apple Silicon و Intel.',
      'index.windows': 'Windows',
      'index.windows_desc': 'توزيع قائم على المثبّت لأجهزة الكمبيوتر في المحلات.',
      'index.linux': 'Linux',
      'index.linux_desc': 'حزم متوافقة مع بيئات Linux المكتبية.',

      /* index – updates */
      'index.update_title': 'دائماً محدَّث',
      'index.update_before': 'يتحقق التطبيق من',
      'index.update_after':
        'للإصدار الأحدث ويفتح رابط التحميل تلقائياً عند توفر تحديث — بدون أي تدخل يدوي.',

      /* downloads */
      'dl.h1': 'التنزيلات',
      'dl.lead': 'استخدم الروابط أدناه لتحميل أحدث إصدار لمنصتك.',
      'dl.beta_note':
        'هذا إصدار تجريبي عام. يُرجى الإبلاغ عن أي مشكلات إلى info@cave.technology.',
      'dl.macos': 'macOS',
      'dl.macos_desc': 'بناء عالمي لـ Apple Silicon و Intel (macOS 12 أو أحدث). افتح ملف القرص واسحب Cave POS إلى التطبيقات. النسخة التجريبية غير موقّعة من Apple بعد: في المرة الأولى انقر بزر الفأرة الأيمن على التطبيق واختر فتح.',
      'dl.macos_btn': 'تحميل لـ macOS',
      'dl.macos_warning': 'نسخة تجريبية للتنزيل اليدوي: التطبيق موقّع بتوقيع محلي مؤقت ولم تعتمد Apple توثيقه. قد يعرض macOS تحذيراً أو يمنع فتحه. لن يتلقى المستخدمون الحاليون إشعار تحديث تلقائياً لهذا الإصدار.',
      'dl.windows': 'Windows',
      'dl.windows_desc': 'مثبّت لنظام Windows 10/11 (64 بت). النسخة التجريبية غير موقّعة بعد: إذا ظهرت شاشة SmartScreen فاختر مزيد من المعلومات ثم تشغيل على أي حال.',
      'dl.windows_btn': 'تحميل لـ Windows',
      'dl.linux': 'Linux',
      'dl.linux_desc': 'حزمة إصدار لبيئات Linux المكتبية.',
      'dl.linux_soon': 'قريباً',
      'index.linux_soon': 'قريباً',
      'dl.feed_title': 'تحديثات التطبيق الداخلية',
      'dl.feed_desc': 'ملف بيان التحديثات الحالي',

      /* support */
      'sup.h1': 'الدعم',
      'sup.intro': 'للمساعدة التقنية، راسلنا على',
      'sup.before_title': 'قبل التواصل مع الدعم',
      'sup.b1': 'أنشئ نسخة احتياطية يدوية من الإعدادات > النسخ الاحتياطي والاستعادة.',
      'sup.b2': 'احصل على إصدار التطبيق من تذييل تسجيل الدخول أو الإعدادات.',
      'sup.b3': 'سجّل إصدار نظام التشغيل والخطوات الدقيقة لإعادة إنتاج المشكلة.',
      'sup.common_title': 'الإجراءات الشائعة',
      'sup.c1': 'تحقق من التحديثات من الإعدادات > أخرى > التحقق من التحديثات.',
      'sup.c2': 'استخدم تدفق مفتاح استرداد المالك عند فقدان بيانات الاعتماد.',
      'sup.c3': 'تحقق من مخرجات الطابعة البديلة إذا كانت الطابعة الحرارية غير متاحة.',
      'sup.notes_title': 'ملاحظات الإصدار',
      'sup.notes_desc':
        'أحدث ملاحظات الإصدار منشورة في ملف البيان وصفحة إصدارات GitHub.',
      'sup.open_manifest': 'فتح latest.json',

      /* privacy */
      'priv.h1': 'سياسة الخصوصية',
      'priv.updated': 'آخر تحديث: 2026-02-16',
      'priv.intro':
        'نقطة مبيع كهف المكتبية تطبيق يعمل دون الإنترنت أولاً. يتم تخزين بيانات عملك محلياً على جهازك، وأنت من يتحكم في النسخ الاحتياطية والاستعادة.',
      'priv.data_title': 'البيانات التي نعالجها',
      'priv.d1': 'بيانات المنتجات والزبائن والمبيعات التي يدخلها فريقك.',
      'priv.d2': 'معلومات حسابات المستخدمين للتحكم في الوصول داخل التطبيق المحلي.',
      'priv.d3': 'إعدادات التشغيل مثل تفضيلات النسخ الاحتياطي وتكوين الإيصالات.',
      'priv.sharing_title': 'مشاركة البيانات',
      'priv.sharing_desc':
        'لا يتطلب التطبيق مزامنة سحابية للعمل. إذا قمت بتصدير أو نسخ احتياطي أو طباعة أو مشاركة الملفات، فإن هذه الإجراءات تحت سيطرتك الكاملة.',
      'priv.security_title': 'الأمان',
      'priv.s1': 'استخدم بيانات اعتماد قوية للمالك وقم بتغيير كلمات المرور بانتظام.',
      'priv.s2': 'احتفظ بمفاتيح الاسترداد دون اتصال في موقع آمن.',
      'priv.s3':
        'احتفظ بنسخ احتياطية مشفرة واحمِ الأجهزة المضيفة بأمان نظام التشغيل.',
      'priv.contact_title': 'التواصل',
      'priv.contact_text': 'لأسئلة الخصوصية، تواصل معنا:',

      /* terms */
      'terms.h1': 'شروط الخدمة',
      'terms.updated': 'آخر تحديث: 2026-02-16',
      'terms.use_title': 'استخدام البرنامج',
      'terms.use_desc':
        'يُقدَّم نقطة مبيع كهف المكتبية للعمليات التجارية المشروعة. أنت مسؤول عن بياناتك والامتثال التنظيمي وبيئة النشر.',
      'terms.license_title': 'الترخيص',
      'terms.license_desc':
        'ما لم يُنص على خلاف ذلك في اتفاقية منفصلة، يُقدَّم البرنامج بموجب ترخيص خاص ولا يمكن إعادة توزيعه أو هندسته عكسياً أو بيعه دون إذن كتابي من كهف.',
      'terms.support_title': 'الدعم والتحديثات',
      'terms.support_desc':
        'قد تتفاوت توافر التحديثات وأوقات استجابة الدعم بناءً على خطتك أو اتفاقيتك مع كهف.',
      'terms.disclaimer_title': 'إخلاء المسؤولية',
      'terms.disclaimer_desc':
        'يُقدَّم البرنامج "كما هو" بدون ضمانات للتشغيل المتواصل. احتفظ بنسخ احتياطية منتظمة واختبر الترقيات قبل النشر الإنتاجي.',
      'terms.liability_title': 'المسؤولية القانونية',
      'terms.liability_desc':
        'إلى أقصى حد يسمح به القانون، لا تتحمل كهف المسؤولية عن الخسائر غير المباشرة أو التبعية الناجمة عن استخدام البرنامج.',
      'terms.contact_title': 'التواصل',
      'terms.contact_text': 'للاستفسارات القانونية، تواصل معنا:',
    },
  };

  Object.assign(T.en, {
    'index.team_configurable': '3 by default; configurable',
    'index.capacity_note': 'These are capacity profiles for new plans, not changes to existing subscriptions. The owner is separate. Local employees and cloud staff have independent allowances set by the admin. Categories and brands have no local count limit. Monthly order allowances reset each UTC calendar month; consult Cave Shops for your plan’s actual benefits.',
    'sup.plans_title': 'Which features does my plan include?',
    'sup.plans_body': 'Cave Shops shows the actual features and numeric allowances of each plan. Additional local employees, cloud staff, branches, product galleries and synchronization are configured separately. Existing subscriptions keep their allowances unless an administrator reviews and applies a plan change.',
  });
  Object.assign(T.ar, {
    'index.team_configurable': '3 افتراضياً؛ قابل للتعديل',
    'index.capacity_note': 'هذه ملفات سعة للخطط الجديدة، وليست تغييرات على الاشتراكات الحالية. حساب المالك منفصل. يحدد المسؤول حدوداً مستقلة للموظفين المحليين وموظفي السحابة. لا حد محلي لعدد التصنيفات والعلامات. تتجدد حصة الطلبات كل شهر بالتوقيت العالمي؛ راجع متاجر كهف لمزايا خطتك الفعلية.',
    'sup.plans_title': 'ما المزايا التي تشملها خطتي؟',
    'sup.plans_body': 'يعرض متاجر كهف المزايا والحدود العددية الفعلية لكل خطة. تُحدد حدود الموظفين المحليين وموظفي السحابة والفروع وصور المنتجات والمزامنة بشكل مستقل. تبقى مزايا الاشتراكات الحالية محفوظة حتى يراجع المسؤول تغيير الخطة ويطبقه.',
  });
  Object.assign(T.en, {
    'brand.shops': 'Cave Shops',
    'priv.diagnostics': 'When cloud sync is enabled, basic till diagnostics include operating system and version, app and runtime versions, processor count, language, timezone, clock health, and sync status. These help diagnose synchronization problems.',
    'priv.sharing_desc': 'Cloud sync is optional. A linked shop sends its synced business records, shop settings and till diagnostics to Cave services. Local selling works offline. You control exports, backups, printing and shared files.',
  "index.meta_title": "Cave POS — Offline Desktop Point of Sale",
  "nav.editions": "Editions",
  "index.eyebrow": "Offline Desktop Point of Sale",
  "index.beta_tag": "Public Beta",
  "index.h1": "Keep your shop moving, even offline.",
  "index.lead": "Fast checkout, clear customer balances and familiar shop management. Work locally, then connect your shop when you want cloud services.",
  "index.btn_download": "Download Beta",
  "index.btn_support": "Support & Docs",
  "index.version_loading": "Latest release: Loading…",
  "index.preview_title": "At the counter",
  "index.preview_saved": "Saved on your computer",
  "index.preview_bread": "Bread · 2 items",
  "index.preview_milk": "Milk · 1 item",
  "index.preview_water": "Water · 1 item",
  "index.preview_total": "Total",
  "index.preview_offline": "Checkout and receipts work offline.",
  "index.tools_eyebrow": "Everyday essentials",
  "index.tools_title": "Everything you need at the till.",
  "index.tools_checkout": "Keep selling offline",
  "index.tools_checkout_body": "Scan barcodes, take payments and print receipts with your data stored on your computer.",
  "index.tools_inventory": "Know your shop",
  "index.tools_inventory_body": "Manage products, stock, customer balances and sales history from one familiar workspace.",
  "index.tools_backup": "Keep a backup",
  "index.tools_backup_body": "Full ZIP backups include database, product images and shop logos, with integrity verification and staged restore recovery. Automatic database snapshots remain available.",
  "index.editions_eyebrow": "Start small. Grow when you need to.",
  "index.editions_title": "Choose how you run your shop.",
  "index.editions_lead": "Try Guest, sign in once for permanent Free activation, or connect through your shop’s subscription.",
  "index.rollout_note": "New capacity model for the next desktop release. Existing plans keep their current prices and allowances until explicitly updated.",
  "index.guest_badge": "No account needed",
  "index.guest_title": "Guest",
  "index.guest_desc": "Get familiar with the till and keep your work locally.",
  "index.guest_products": "100 active products",
  "index.guest_customers": "100 customers",
  "index.guest_cashiers": "1 cashier account",
  "index.local_history": "Local sales history, receipts and backups",
  "index.guest_cta": "Try Cave POS",
  "index.free_badge": "Permanent offline activation",
  "index.free_title": "Registered Free",
  "index.free_desc": "Register once for unlimited local products and customers, with three employees plus the owner. Your local shop stays on your computer.",
  "index.free_products": "Unlimited local products",
  "index.free_customers": "Unlimited local customers",
  "index.free_cashiers": "3 local employees, plus the owner",
  "index.free_expiry": "Free activation has no expiry",
  "index.free_cta": "Create a Cave account",
  "index.connected_badge": "One shop subscription",
  "index.connected_title": "Connected",
  "index.connected_desc": "Bring your web, mobile and desktop operations together with an eligible Cave Shops plan.",
  "index.connected_sync": "Monthly cloud order allowances",
  "index.connected_usage": "Clear storage and usage warnings",
  "index.connected_archive": "Private history archives with download and restore",
  "index.connected_local": "Local selling continues when cloud sync pauses",
  "index.connected_cta": "Explore shop plans",
  "index.capacity_caption": "Edition allowances",
  "index.capacity_label": "Capacity",
  "index.starter_title": "Connected Starter",
  "index.growth_title": "Connected Growth",
  "index.products_label": "Local products",
  "index.unlimited": "Unlimited",
  "index.cloud_products": "Cloud products",
  "index.cloud_customers": "Cloud customers",
  "index.cloud_staff": "Cloud staff seats",
  "index.customers_label": "Local customers",
  "index.cashiers_label": "Local employees (owner separate)",
  "index.cloud_orders_label": "Cloud orders per month",
  "index.not_included": "Not included",
  "index.history_label": "Detailed cloud history",
  "index.history_12": "12 months",
  "index.history_24": "24 months",
  "index.storage_label": "Cloud media storage",
  "index.capacity_note": "The owner account is separate. Categories and brands have no local count limit. Cloud catalog limits include saved records; availability and features depend on your shop’s plan. Monthly allowances reset at the start of each UTC calendar month.",
  "index.data_eyebrow": "Your data stays usable",
  "index.data_title": "Room to grow, without losing your history.",
  "index.data_limits": "Limits that respect your shop",
  "index.data_limits_body": "Guest has introductory local limits. Register with Cave once for unlimited local records. When a linked cloud catalog is full, new products and customers are saved locally and wait for synchronization.",
  "index.data_sync": "Know what has synced",
  "index.data_sync_body": "When your cloud allowance is used, new desktop sales wait locally. Remote orders, stock and reports may be out of date until synchronization resumes.",
  "index.data_expiry": "A dependable Free fallback",
  "index.data_expiry_body": "Registered local products and customers stay unlimited when a paid plan ends. The employee allowance returns to three plus the owner. Existing employees remain usable; adding or reactivating employees above the allowance requires an eligible paid plan.",
  "index.data_registration": "Registration does not upload your local catalog or sales, and it does not publish a storefront. You choose when to link a shop and enable synchronization.",
  "index.platforms_title": "Platforms",
  "index.macos": "macOS",
  "index.macos_desc": "Optimized desktop build for Apple Silicon and Intel hardware.",
  "index.windows": "Windows",
  "index.windows_desc": "Installer-based distribution for store PCs and workstations.",
  "index.linux": "Linux",
  "index.linux_desc": "Bundle-friendly packaging for Linux desktop environments.",
  "index.linux_soon": "Coming Soon",
  "index.connected_work_title": "One shop, across your devices.",
  "index.connected_work_body": "Use the same Cave Shops subscription for web, mobile and eligible desktop features. Choose your plan on Cave Shops and manage your shop where it suits you.",
  "index.connected_work_cta": "Open Cave Shops",
  "brand.name": "Cave POS"
});
  Object.assign(T.ar, {
    'brand.shops': 'متاجر كهف',
    'priv.diagnostics': 'عند تفعيل المزامنة السحابية، تشمل معلومات الجهاز الأساسية نظام التشغيل وإصداره، وإصداري البرنامج وبيئة التشغيل، وعدد المعالجات، واللغة، والمنطقة الزمنية، وسلامة الساعة وحالة المزامنة. تساعد هذه المعلومات في تشخيص مشاكل المزامنة.',
    'priv.sharing_desc': 'المزامنة السحابية اختيارية. يرسل المتجر المرتبط سجلات العمل التي تتم مزامنتها وإعدادات المتجر ومعلومات التشخيص إلى خدمات كهف. يعمل البيع المحلي دون إنترنت، وتتحكم أنت بالتصدير والنسخ الاحتياطية والطباعة ومشاركة الملفات.',
  "brand.name": "Cave POS",
  "nav.editions": "الإصدارات",
  "index.h1": "استمر في إدارة متجرك، حتى دون إنترنت.",
  "index.lead": "دفع سريع وأرصدة زبائن واضحة وإدارة متجر مألوفة. اعمل محلياً، ثم اربط متجرك عندما تحتاج الخدمات السحابية.",
  "index.preview_title": "عند الكاشير",
  "index.preview_saved": "محفوظ على جهازك",
  "index.preview_bread": "خبز · قطعتان",
  "index.preview_milk": "حليب · قطعة واحدة",
  "index.preview_water": "ماء · قطعة واحدة",
  "index.preview_total": "الإجمالي",
  "index.preview_offline": "البيع والإيصالات يعملان دون إنترنت.",
  "index.tools_eyebrow": "أساسيات العمل اليومي",
  "index.tools_title": "كل ما تحتاجه عند الكاشير.",
  "index.tools_checkout": "استمر بالبيع دون إنترنت",
  "index.tools_checkout_body": "امسح الباركود وسجّل المدفوعات واطبع الإيصالات، مع حفظ البيانات على جهازك.",
  "index.tools_inventory": "اعرف تفاصيل متجرك",
  "index.tools_inventory_body": "أدر المنتجات والمخزون وأرصدة الزبائن وسجل المبيعات من مكان واحد مألوف.",
  "index.tools_backup": "احتفظ بنسخة احتياطية",
  "index.tools_backup_body": "تشمل نسخ ZIP الكاملة قاعدة البيانات وصور المنتجات وشعار المتجر، مع التحقق من السلامة واستعادة قابلة للاسترداد. تبقى النسخ التلقائية لقاعدة البيانات متاحة.",
  "index.editions_eyebrow": "ابدأ بحجم صغير، وتوسّع عندما تحتاج.",
  "index.editions_title": "اختر طريقة تشغيل متجرك.",
  "index.editions_lead": "جرّب إصدار الضيف، أو سجّل الدخول مرة واحدة للتفعيل المجاني الدائم، أو اربط المتجر من خلال اشتراكه.",
  "index.rollout_note": "نموذج السعة الجديد للإصدار المكتبي القادم. تحتفظ الاشتراكات الحالية بأسعارها وحدودها حتى تحديثها بشكل صريح.",
  "index.guest_badge": "دون حساب",
  "index.guest_title": "الضيف",
  "index.guest_desc": "تعرّف على نقطة المبيع واحتفظ بعملك محلياً.",
  "index.guest_products": "100 منتج نشط",
  "index.guest_customers": "100 زبون",
  "index.guest_cashiers": "حساب كاشير واحد",
  "index.local_history": "سجل مبيعات وإيصالات ونسخ احتياطية محلية",
  "index.guest_cta": "جرّب نقطة مبيع كهف",
  "index.free_badge": "تفعيل دائم دون إنترنت",
  "index.free_title": "المجاني المسجّل",
  "index.free_desc": "سجّل مرة واحدة للحصول على منتجات وزبائن محليين بلا حدود وثلاثة موظفين إضافةً إلى المالك. يبقى متجرك المحلي على جهازك.",
  "index.free_products": "منتجات محلية بلا حدود",
  "index.free_customers": "زبائن محليون بلا حدود",
  "index.free_cashiers": "٣ موظفين محليين إضافةً إلى المالك",
  "index.free_expiry": "التفعيل المجاني لا تنتهي صلاحيته",
  "index.free_cta": "أنشئ حساب كهف",
  "index.connected_badge": "اشتراك واحد للمتجر",
  "index.connected_title": "المتصل",
  "index.connected_desc": "اجمع إدارة الويب والموبايل والكمبيوتر باشتراك متاجر كهف يدعم المزايا المطلوبة.",
  "index.connected_sync": "حصة شهرية للطلبات السحابية",
  "index.connected_usage": "تنبيهات واضحة للاستخدام والمساحة",
  "index.connected_archive": "أرشيف خاص للسجل مع التنزيل والاستعادة",
  "index.connected_local": "يستمر البيع المحلي عند توقف المزامنة",
  "index.connected_cta": "استعرض اشتراكات المتجر",
  "index.capacity_caption": "السعة المتاحة لكل إصدار",
  "index.capacity_label": "السعة",
  "index.starter_title": "المتصل - البداية",
  "index.growth_title": "المتصل - النمو",
  "index.products_label": "المنتجات المحلية",
  "index.unlimited": "بلا حدود",
  "index.cloud_products": "المنتجات السحابية",
  "index.cloud_customers": "الزبائن السحابيون",
  "index.cloud_staff": "حسابات موظفي السحابة",
  "index.customers_label": "الزبائن المحليون",
  "index.cashiers_label": "الموظفون المحليون (المالك منفصل)",
  "index.cloud_orders_label": "الطلبات السحابية شهرياً",
  "index.not_included": "غير مشمول",
  "index.history_label": "سجل السحابة التفصيلي",
  "index.history_12": "12 شهراً",
  "index.history_24": "24 شهراً",
  "index.storage_label": "مساحة الصور السحابية",
  "index.capacity_note": "حساب المالك مستقل. لا يوجد حد عددي محلي للفئات والعلامات. تشمل حدود الكتالوج السحابي السجلات المحفوظة؛ المزايا والتوفر بحسب اشتراك المتجر. تتجدد الحصص الشهرية في بداية الشهر بتوقيت UTC.",
  "index.data_eyebrow": "تبقى بياناتك قابلة للاستخدام",
  "index.data_title": "توسّع دون فقدان سجلك.",
  "index.data_limits": "حدود تراعي عمل متجرك",
  "index.data_limits_body": "لإصدار الضيف حدود محلية تمهيدية. سجّل لدى كهف مرة واحدة لسجلات محلية بلا حدود. عند امتلاء كتالوج السحابة المرتبط، تُحفظ المنتجات والزبائن الجدد محلياً وتنتظر المزامنة.",
  "index.data_sync": "اعرف ما تمت مزامنته",
  "index.data_sync_body": "عند اكتمال حصة السحابة، تنتظر المبيعات المكتبية الجديدة محلياً. قد تكون الطلبات والمخزون والتقارير البعيدة غير محدّثة حتى استئناف المزامنة.",
  "index.data_expiry": "العودة إلى المجاني بثقة",
  "index.data_expiry_body": "تبقى المنتجات والزبائن المحليون بلا حدود عند انتهاء الاشتراك المدفوع. يعود العدد المتاح إلى ثلاثة موظفين إضافةً إلى المالك. يستمر استخدام الموظفين الحاليين؛ إضافة أو إعادة تفعيل موظفين فوق الحد تحتاج اشتراكاً مدفوعاً مناسباً.",
  "index.data_registration": "التسجيل لا يرفع الكتالوج أو المبيعات المحلية ولا ينشر واجهة متجر. أنت تختار ربط المتجر وتفعيل المزامنة.",
  "index.connected_work_title": "متجر واحد على أجهزتك.",
  "index.connected_work_body": "استخدم اشتراك متاجر كهف نفسه للويب والموبايل والمزايا المكتبية المشمولة. اختر اشتراكك على متاجر كهف وأدر المتجر من الجهاز الذي يناسبك.",
  "index.connected_work_cta": "افتح متاجر كهف"
});

  Object.assign(T.en, {"index.local_security_title": "A local account for your till"});
  Object.assign(T.en, {"index.storage_starter": "1 GiB", "index.storage_growth": "5 GiB"});
  Object.assign(T.ar, {"index.storage_starter": "1 غيغابايت", "index.storage_growth": "5 غيغابايت"});
  Object.assign(T.en, {"index.local_security_body": "Choose Open shop, a local PIN or a local password. Local accounts stay separate from your Cave account. Owners manage sign-in and recovery in Security."});
  Object.assign(T.en, {"index.maintenance_title": "Archive and optimize when needed"});
  Object.assign(T.en, {"index.maintenance_body": "Preview fully paid receipts, save a verified backup and printable PDF/CSV summary, then confirm archival. Debt, stock and lifetime reports stay intact. Archived receipts remain searchable and can return to active history."});
  Object.assign(T.en, {"index.tools_backup_body": "Versioned full ZIP backups include the database, images, CSV records and a PDF summary. Browse historical backups without replacing current data. Verified automatic database snapshots remain available.", "index.navigation_title": "Keep your place as you work", "index.navigation_body": "Move between screens without resetting the drawer, searches or page position. Local Owner, Local Employees and Cave Account settings stay separate, with explanations beside technical options.", "index.local_security_body": "Choose Open shop, PIN or password with clear radio choices. Select an employee without typing a username. Cave sign-in, registration and account editing open in your browser; local access works offline."});
  Object.assign(T.en, {"index.premium_title": "A simpler screen for every shop"});
  Object.assign(T.en, {"index.premium_body": "Paid tools have useful locked previews. Owners can hide premium previews from Settings to keep daily work simple. Local selling, backup and recovery remain available."});
  Object.assign(T.en, {"sup.local_title": "Is my local account a Cave account?"});
  Object.assign(T.en, {"sup.local_body": "Your local owner and employees belong to this computer. Open shop mode needs no local password. Create a free Cave account online and sign in once in Account settings for unlimited local products and customers, with three employees plus the owner. Larger teams require an eligible paid plan."});
  Object.assign(T.en, {"sup.recovery_title": "What if I forget my local credentials?"});
  Object.assign(T.en, {"sup.recovery_body": "Use the recovery key from your local setup. If it is lost too, share the Installation ID from the login recovery screen with Cave support. After verifying ownership, a Cave super admin can issue a short-lived unlock code for that installation. Cave account password reset is separate."});
  Object.assign(T.en, {'sup.capacity_title': 'The new edition model', 'sup.register_title': 'Will registration upload my shop?', 'sup.quota_title': 'What happens when my cloud allowance is used?', 'sup.expiry_title': 'What happens when a paid license expires?'});
  Object.assign(T.ar, {"index.local_security_title": "حساب محلي لنقطة المبيع"});
  Object.assign(T.ar, {"index.local_security_body": "اختر المتجر المفتوح أو رمز PIN محلياً أو كلمة مرور محلية. الحسابات المحلية مستقلة عن حساب كهف. يدير المالك تسجيل الدخول والاسترداد من الأمان."});
  Object.assign(T.ar, {"index.maintenance_title": "أرشف وحسّن عند الحاجة"});
  Object.assign(T.ar, {"index.maintenance_body": "عاين الإيصالات المدفوعة بالكامل، واحفظ نسخة موثقة وملخص PDF وCSV قابلين للطباعة، ثم أكّد الأرشفة. تبقى الديون والمخزون والتقارير التاريخية محفوظة. يمكن البحث في الإيصالات المؤرشفة وإرجاعها إلى السجل النشط."});
  Object.assign(T.ar, {"index.tools_backup_body": "تشمل نسخ ZIP الكاملة معلومات الإصدار وقاعدة البيانات والصور وسجلات CSV وملخص PDF. تصفّح النسخ القديمة دون استبدال البيانات الحالية. تبقى النسخ التلقائية الموثقة لقاعدة البيانات متاحة.", "index.navigation_title": "احتفظ بمكانك أثناء العمل", "index.navigation_body": "تنقّل بين الصفحات دون إعادة ضبط القائمة أو البحث أو موضع الصفحة. إعدادات المالك المحلي والموظفين المحليين وحساب كهف مستقلة، مع شرح للخيارات التقنية.", "index.local_security_body": "اختر المتجر المفتوح أو PIN أو كلمة المرور بخيارات واضحة. اختر الموظف دون كتابة اسم مستخدم. يفتح دخول كهف والتسجيل وتعديل الحساب في المتصفح؛ يعمل الدخول المحلي دون إنترنت."});
  Object.assign(T.ar, {"index.premium_title": "واجهة أبسط لكل متجر"});
  Object.assign(T.ar, {"index.premium_body": "تُعرض الأدوات المدفوعة بمعاينات مقفلة مفيدة. يستطيع المالك إخفاء معاينات المزايا المدفوعة من الإعدادات لتبسيط العمل اليومي. تبقى المبيعات والنسخ الاحتياطي والاسترداد المحلي متاحة."});
  Object.assign(T.ar, {"sup.local_title": "هل الحساب المحلي هو حساب كهف؟"});
  Object.assign(T.ar, {"sup.local_body": "المالك والموظفون المحليون يخصون هذا الجهاز. لا يحتاج وضع المتجر المفتوح إلى كلمة مرور محلية. أنشئ حساب كهف مجانياً وسجّل الدخول مرة واحدة في إعدادات الحساب للحصول على منتجات وزبائن محليين بلا حدود وثلاثة موظفين إضافةً إلى المالك. الفرق الأكبر تحتاج اشتراكاً مدفوعاً مناسباً."});
  Object.assign(T.ar, {"sup.recovery_title": "ماذا لو نسيت بيانات الدخول المحلية؟"});
  Object.assign(T.ar, {"sup.recovery_body": "استخدم مفتاح الاسترداد من الإعداد المحلي. إذا فُقد أيضاً، شارك مع دعم كهف معرّف التثبيت من شاشة استرداد الدخول. بعد التحقق من الملكية، يستطيع مسؤول كهف إصدار رمز فتح مؤقت لهذا التثبيت. إعادة تعيين كلمة مرور حساب كهف مستقلة."});
  Object.assign(T.ar, {'sup.capacity_title': 'نموذج الإصدارات الجديد', 'sup.register_title': 'هل يرفع التسجيل بيانات المتجر؟', 'sup.quota_title': 'ماذا يحدث عند اكتمال حصة السحابة؟', 'sup.expiry_title': 'ماذا يحدث عند انتهاء الترخيص المدفوع؟'});

  /* ─────────────────────────────────────────────────────
     State
  ───────────────────────────────────────────────────── */
  Object.assign(T.en, {
    'nav.screenshots': 'Screenshots',
    'screens.title': 'Take a look inside the desktop app.',
    'screens.lead': 'Actual desktop screens with sample shop data. Open any image for a closer look.',
    'screens.pos': 'A clear workspace for checkout',
    'screens.products': 'Your products and stock in one place',
    'screens.dashboard': 'An overview of your shop',
    'display.eyebrow': 'Customer display',
    'display.title': 'Show every sale to your customer.',
    'display.lead': 'Put a second screen in front of your customer: the items as you scan them, the total, the change and a thank-you. On a second monitor, or on a tablet over Wi-Fi.',
    'display.p1': 'Names, quantities and prices only. Never costs, stock or other customers.',
    'display.p2': 'English or Arabic, light, dark or black, with your logo, a welcome message and your own pictures.',
    'display.p3': 'Plug in a monitor and it opens by itself. Unplug it and it closes.',
    'display.cta': 'How it works',
    'screens.display': 'The customer display, facing your customer',
    'screens.close': 'Close screenshot',
    'screens.open': 'Enlarge screenshot',
  });
  Object.assign(T.ar, {
    'nav.screenshots': 'صور البرنامج',
    'screens.title': 'تعرّف على برنامج نقطة مبيع من الداخل.',
    'screens.lead': 'صور فعلية للبرنامج ببيانات متجر تجريبية. افتح أي صورة للاطلاع عليها بحجم أكبر.',
    'screens.pos': 'مساحة واضحة لإتمام البيع',
    'screens.products': 'منتجاتك ومخزونك في مكان واحد',
    'screens.dashboard': 'نظرة عامة على متجرك',
    'display.eyebrow': 'شاشة الزبون',
    'display.title': 'اعرض كل عملية بيع لزبونك.',
    'display.lead': 'ضع شاشة ثانية أمام زبونك: المشتريات أثناء مسحها والإجمالي والباقي ورسالة شكر. على شاشة ثانية أو على جهاز لوحي عبر الواي فاي.',
    'display.p1': 'الأسماء والكميات والأسعار فقط. لا تكلفة ولا مخزون ولا زبائن آخرون.',
    'display.p2': 'بالإنجليزية أو العربية، بمظهر فاتح أو داكن أو أسود، مع شعارك ورسالة ترحيب وصورك الخاصة.',
    'display.p3': 'صِلْ شاشة فتُفتح تلقائياً، وافصلها فتُغلق.',
    'display.cta': 'كيف تعمل',
    'screens.display': 'شاشة الزبون أمام زبونك',
    'screens.close': 'إغلاق الصورة',
    'screens.open': 'تكبير الصورة',
  });
  // Localize brand names throughout Arabic copy while preserving addresses.
  for (const key of Object.keys(T.ar)) {
    T.ar[key] = T.ar[key].replace(/\bCave Shops\b/g, 'متاجر كهف')
      .replace(/\bCave POS\b/g, 'نقطة مبيع كهف')
      .replace(/\bCave\b/g, 'كهف').replace(/\bPOS\b/g, 'نقطة مبيع');
  }

  let fetchedVersion = null; // null = loading | false = unavailable | string = "1.2.3"

  /* ─────────────────────────────────────────────────────
     Version label
  ───────────────────────────────────────────────────── */
  function renderVersionLabel() {
    const el = document.getElementById('latest-version-label');
    if (!el) return;
    const lang = document.documentElement.lang || 'en';
    if (fetchedVersion === null) {
      el.textContent = T[lang]['index.version_loading'] || T.en['index.version_loading'];
    } else if (fetchedVersion === false) {
      el.textContent = lang === 'ar' ? 'أحدث إصدار: غير متاح' : 'Latest release: unavailable';
    } else {
      el.textContent =
        lang === 'ar' ? `أحدث إصدار: v${fetchedVersion}` : `Latest release: v${fetchedVersion}`;
    }
  }

  const latestLabel = document.getElementById('latest-version-label');
  if (latestLabel) {
    const controller = new AbortController();
    const timeout = setTimeout(() => controller.abort(), 8000);
    fetch('/updates/latest.json', { cache: 'no-store', signal: controller.signal })
      .then((res) => {
        if (!res.ok) throw new Error(`HTTP ${res.status}`);
        return res.json();
      })
      .then((data) => {
        fetchedVersion = typeof data.version === 'string' && /^\d+\.\d+\.\d+(?:[-+][0-9A-Za-z.-]+)*$/.test(data.version.trim())
          ? data.version.trim() : false;
        renderVersionLabel();
      })
      .catch(() => {
        fetchedVersion = false;
        renderVersionLabel();
      })
      .finally(() => clearTimeout(timeout));
  }

  /* ─────────────────────────────────────────────────────
     Year
  ───────────────────────────────────────────────────── */
  const year = String(new Date().getFullYear());
  document.querySelectorAll('.js-year').forEach((el) => {
    el.textContent = year;
  });

  /* ─────────────────────────────────────────────────────
     Apply language
  ───────────────────────────────────────────────────── */
  function applyLang(lang) {
    lang = /^ar(?:[-_]|$)/i.test(lang || '') ? 'ar' : 'en';
    const t = T[lang] || T.en;
    const isRTL = lang === 'ar';

    document.documentElement.lang = lang;
    document.documentElement.dir = isRTL ? 'rtl' : 'ltr';

    /* visible text nodes + <title> */
    document.querySelectorAll('[data-i18n]').forEach((el) => {
      const val = t[el.dataset.i18n];
      if (val !== undefined) {
        if (el.tagName === 'TITLE') {
          document.title = val;
        } else {
          el.textContent = val;
        }
      }
    });

    /* meta[content] attributes — description, og:*, twitter:* */
    document.querySelectorAll('[data-i18n-content]').forEach((el) => {
      const val = t[el.dataset.i18nContent];
      if (val !== undefined) el.setAttribute('content', val);
    });

    /* img[alt] attributes */
    document.querySelectorAll('[data-i18n-alt]').forEach((el) => {
      const val = t[el.dataset.i18nAlt];
      if (val !== undefined) el.setAttribute('alt', val);
    });

    /* version label */
    renderVersionLabel();
    applyScreenshots();
    document.querySelectorAll('[data-i18n-label]').forEach(element => {
      element.setAttribute('aria-label', t[element.dataset.i18nLabel]);
    });
    document.querySelectorAll('.screenshot-open').forEach(button => {
      button.setAttribute('aria-label', `${t['screens.open']}: ${button.querySelector('img').alt}`);
    });
    if (screenshotDialog?.open) updateScreenshot();

    /* lang toggle label: show the OTHER language name */
    const btn = document.getElementById('lang-toggle');
    if (btn) btn.textContent = isRTL ? 'English' : 'العربية';

    try { localStorage.setItem('cave-pos-lang', lang); } catch (_) { /* Private mode. */ }
    renderThemeButton();
  }

  /* ─────────────────────────────────────────────────────
     Theme: light, dark, black or auto
  ───────────────────────────────────────────────────── */
  const THEMES = ['light', 'dark', 'black', 'auto'];
  const THEME_NAMES = {
    en: { light: 'Light', dark: 'Dark', black: 'Black', auto: 'System' },
    ar: { light: 'فاتح', dark: 'داكن', black: 'أسود', auto: 'النظام' },
  };
  const THEME_ICONS = {
    light: '<svg viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="1.7" stroke-linecap="round" aria-hidden="true"><circle cx="12" cy="12" r="4"/><path d="M12 2v2m0 16v2M2 12h2m16 0h2M5 5l1.4 1.4m11.2 11.2L19 19M5 19l1.4-1.4M17.6 6.4 19 5"/></svg>',
    dark: '<svg viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="1.7" stroke-linejoin="round" aria-hidden="true"><path d="M20.8 13.2A9 9 0 0 1 10.8 3.2 9 9 0 1 0 20.8 13.2Z"/></svg>',
    black: '<svg viewBox="0 0 24 24" fill="currentColor" stroke="currentColor" stroke-width="1.7" aria-hidden="true"><circle cx="12" cy="12" r="8"/></svg>',
    auto: '<svg viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="1.7" stroke-linecap="round" stroke-linejoin="round" aria-hidden="true"><rect x="3" y="4" width="18" height="12" rx="2"/><path d="M8 20h8M12 16v4"/></svg>',
  };
  /* The visitor's choice (auto until they pick) and the platform's default
     dark theme (an admin setting, cached on this device). */
  function themeChoice() {
    try {
      const saved = localStorage.getItem('cave-pos-theme');
      return THEMES.includes(saved) ? saved : 'auto';
    } catch (_) { return 'auto'; }
  }
  function platformDarkTheme() {
    try { return localStorage.getItem('cave-pos-default-dark') === 'black' ? 'black' : 'dark'; } catch (_) { return 'dark'; }
  }
  function shownTheme() { return document.documentElement.dataset.shown || 'light'; }
  function applyTheme() {
    window.cavePosTheme.apply(window.cavePosTheme.resolve(themeChoice(), platformDarkTheme()));
    applyScreenshots();
    renderThemeButton();
  }
  /* The screenshots follow the language and the theme shown. */
  function applyScreenshots() {
    const lang = document.documentElement.lang === 'ar' ? 'ar' : 'en';
    const theme = shownTheme();
    document.querySelectorAll('[data-screenshot]').forEach(image => {
      image.src = `/assets/screenshots/${image.dataset.screenshot}-${lang}-${theme}.webp`;
    });
    if (typeof screenshotDialog !== 'undefined' && screenshotDialog?.open) updateScreenshot();
  }
  function renderThemeButton() {
    const button = document.getElementById('theme-toggle');
    if (!button) return;
    const lang = document.documentElement.lang === 'ar' ? 'ar' : 'en';
    const choice = themeChoice();
    const names = THEME_NAMES[lang];
    button.innerHTML = THEME_ICONS[choice];
    button.setAttribute('aria-label', lang === 'ar' ? `المظهر: ${names[choice]}` : `Theme: ${names[choice]}`);
    button.removeAttribute('aria-pressed');
    button.title = button.getAttribute('aria-label');
    if (typeof renderThemeMenu === 'function') renderThemeMenu();
  }
  /* The theme button opens a menu of the four choices, like the Cave Shops
     website: Light, Dark, Black, System. */
  function chooseTheme(next) {
    try { localStorage.setItem('cave-pos-theme', next); } catch (_) { /* Private mode. */ }
    // Storage may be blocked: still show the pick for this visit.
    window.cavePosTheme.apply(window.cavePosTheme.resolve(next, platformDarkTheme()));
    applyScreenshots();
    renderThemeButton();
    renderThemeMenu();
  }
  const themeButton = document.getElementById('theme-toggle');
  let themeMenu = null;
  function closeThemeMenu(focusButton) {
    if (!themeMenu || themeMenu.hidden) return;
    themeMenu.hidden = true;
    themeButton.setAttribute('aria-expanded', 'false');
    if (focusButton) themeButton.focus();
  }
  function renderThemeMenu() {
    if (!themeMenu) return;
    const lang = document.documentElement.lang === 'ar' ? 'ar' : 'en';
    const choice = themeChoice();
    themeMenu.setAttribute('aria-label', lang === 'ar' ? 'المظهر' : 'Theme');
    themeMenu.innerHTML = THEMES.map((name) =>
      `<li role="none"><button type="button" role="menuitemradio" aria-checked="${name === choice}" data-theme-choice="${name}">${THEME_ICONS[name]}<span>${THEME_NAMES[lang][name]}</span><svg class="check" viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="2" stroke-linecap="round" stroke-linejoin="round" aria-hidden="true"><path d="M5 12.5l4.5 4.5L19 7.5"/></svg></button></li>`).join('');
    themeMenu.querySelectorAll('button').forEach((item) => item.addEventListener('click', () => {
      chooseTheme(item.dataset.themeChoice);
      closeThemeMenu(true);
    }));
  }
  if (themeButton) {
    const wrap = document.createElement('div');
    wrap.className = 'theme-menu-wrap';
    themeButton.parentNode.insertBefore(wrap, themeButton);
    wrap.appendChild(themeButton);
    themeMenu = document.createElement('ul');
    themeMenu.className = 'theme-menu';
    themeMenu.id = 'theme-menu';
    themeMenu.setAttribute('role', 'menu');
    themeMenu.hidden = true;
    wrap.appendChild(themeMenu);
    themeButton.setAttribute('aria-haspopup', 'menu');
    themeButton.setAttribute('aria-expanded', 'false');
    themeButton.setAttribute('aria-controls', 'theme-menu');
    renderThemeMenu();
    themeButton.addEventListener('click', () => {
      const opening = themeMenu.hidden;
      themeMenu.hidden = !opening;
      themeButton.setAttribute('aria-expanded', String(opening));
      if (opening) (themeMenu.querySelector('[aria-checked="true"]') || themeMenu.querySelector('button')).focus();
    });
    document.addEventListener('click', (event) => { if (!wrap.contains(event.target)) closeThemeMenu(false); });
    wrap.addEventListener('keydown', (event) => {
      if (event.key === 'Escape') { closeThemeMenu(true); return; }
      if (event.key !== 'ArrowDown' && event.key !== 'ArrowUp') return;
      const items = [...themeMenu.querySelectorAll('button')];
      if (themeMenu.hidden || !items.length) return;
      event.preventDefault();
      const at = items.indexOf(document.activeElement);
      items[(at + (event.key === 'ArrowDown' ? 1 : -1) + items.length) % items.length].focus();
    });
  }
  /* Auto follows the device as it changes. */
  try {
    window.matchMedia('(prefers-color-scheme: dark)').addEventListener('change', () => {
      if (themeChoice() === 'auto') applyTheme();
    });
  } catch (_) { /* Old browsers. */ }
  /* The platform's default dark theme, from the public settings document.
     Cached for next time; a failure leaves the cached (or Dark) default. */
  (async function loadPlatformDefault() {
    try {
      const controller = new AbortController();
      const timer = setTimeout(() => controller.abort(), 5000);
      const response = await fetch('https://firestore.googleapis.com/v1/projects/cave-shops/databases/(default)/documents/appConfig/public', { signal: controller.signal });
      clearTimeout(timer);
      if (!response.ok) return;
      const value = (await response.json())?.fields?.defaultDarkTheme?.stringValue;
      const wanted = value === 'black' ? 'black' : 'dark';
      if (wanted === platformDarkTheme()) return;
      try { localStorage.setItem('cave-pos-default-dark', wanted); } catch (_) { /* Private mode. */ }
      if (themeChoice() === 'auto') applyTheme();
    } catch (_) { /* Offline or blocked: keep the default. */ }
  })();

  /* ─────────────────────────────────────────────────────
     Boot
  ───────────────────────────────────────────────────── */
  const screenshotDialog = document.getElementById('screenshot-dialog');
  let selectedScreenshot = null;
  function updateScreenshot() {
    if (!selectedScreenshot || !screenshotDialog) return;
    const image = screenshotDialog.querySelector('img');
    image.src = selectedScreenshot.src;
    image.alt = selectedScreenshot.alt;
    screenshotDialog.querySelector('figcaption').textContent = selectedScreenshot.alt;
  }
  document.querySelectorAll('.screenshot-open').forEach(button => {
    button.addEventListener('click', () => {
      selectedScreenshot = button.querySelector('img');
      updateScreenshot();
      screenshotDialog.showModal();
    });
  });
  screenshotDialog?.querySelector('.screenshot-close').addEventListener('click', () => screenshotDialog.close());
  screenshotDialog?.addEventListener('click', event => {
    if (event.target === screenshotDialog) screenshotDialog.close();
  });
  applyLang(document.documentElement.lang);
  renderThemeButton();

  /* ─────────────────────────────────────────────────────
     Toggle
  ───────────────────────────────────────────────────── */
  const langBtn = document.getElementById('lang-toggle');
  if (langBtn) {
    langBtn.addEventListener('click', () => {
      const next = document.documentElement.lang === 'ar' ? 'en' : 'ar';
      applyLang(next);
    });
  }
})();
