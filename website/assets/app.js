(() => {
  // One local English/Arabic dictionary for the current independent edition.
  const T = {
    en: {
      "brand.cave": "Cave",
      "brand.name": "Cave POS",
      "brand.poweredBy": "Powered by",
      "brand.shops": "Cave Shops",
      "display.cta": "Discuss your setup",
      "display.eyebrow": "An optional display preview",
      "display.lead":
        "Preview a customer-facing view of items, totals and change. Contact us to check support for your monitor or tablet before use.",
      "display.p1":
        "A focused customer view, separate from staff-only stock and cost details.",
      "display.p2":
        "English and Arabic layouts, with light, dark and black themes.",
      "display.p3":
        "Discuss your display and printer setup before planning a rollout.",
      "display.title": "Give customers a clearer view.",
      "dl.beta_note":
        "A new public installer is not available on this page yet. Please contact Cave about the private beta.",
      "dl.contact": "Discuss beta access",
      "dl.feed_desc":
        "Saved update information for earlier app versions. It does not describe the upcoming private beta.",
      "dl.feed_title": "Earlier release information",
      "dl.h1": "Beta access and platforms",
      "dl.lead":
        "The next free offline edition is being prepared for a private beta. Tell us about your shop and equipment to discuss access.",
      "dl.linux": "Linux",
      "dl.linux_desc": "A Linux release is not available here.",
      "dl.macos": "macOS",
      "dl.macos_desc":
        "The private beta is being tested on macOS. These local test packages are not Apple-notarized installers.",
      "dl.meta_desc":
        "Cave POS private beta status, platform information and how to discuss your shop with Cave.",
      "dl.meta_title": "Cave POS beta availability",
      "dl.pending": "In preparation",
      "dl.windows": "Windows",
      "dl.windows_desc":
        "Windows availability will follow a separate build and device test.",
      "footer.rights": "Cave. All rights reserved.",
      "index.beta_tag": "Private beta in preparation",
      "index.btn_download": "Explore the features",
      "index.btn_support": "Ask about the beta",
      "index.cloud_badge": "Optional · in preparation",
      "index.cloud_body":
        "Cave Cloud brings plan, subscription and payment management together. It is being prepared separately; paid plans are not available here.",
      "index.cloud_identity": "Cave Accounts is the only online sign-in",
      "index.cloud_no_store": "No automatic catalog upload or storefront",
      "index.cloud_records":
        "Cloud commercial records stay separate from till data",
      "index.cloud_staff":
        "Additional paid employee capacity is being prepared",
      "index.cloud_title": "Cave Cloud, separately",
      "index.editions_eyebrow": "Free offline comes first",
      "index.editions_lead":
        "An account and subscription are not required for the free offline edition. Optional Cave Cloud services are separate from your daily till work.",
      "index.editions_title": "Connect by choice. Keep working locally.",
      "index.eyebrow": "Independent desktop point of sale",
      "index.family_body":
        "Cave Shops is a separate online-store product. Cave POS does not require a Shops account, subscription or synchronized business database.",
      "index.family_cta": "Explore Cave Shops",
      "index.family_title": "Part of the Cave family. Independently useful.",
      "index.h1": "Your shop. Ready for the day.",
      "index.lead":
        "From the first barcode to the final receipt, keep checkout, stock and customer balances in one local workspace. Essential selling works without an account or internet.",
      "index.local_security_body":
        "Use Open shop, a PIN or a password. Local owners and employees are separate from a Cave online account; protect your recovery key.",
      "index.local_security_title": "Local access, your choice",
      "index.maintenance_body":
        "Preview eligible paid receipts, save the backup and summary, then confirm archival. Customer debt and stock are not silently erased.",
      "index.maintenance_title": "Review before you archive",
      "index.meta_desc":
        "An independent desktop workspace for checkout, stock, customer balances and local backups. Explore the free offline edition and upcoming private beta.",
      "index.meta_title": "Cave POS — Your shop, offline first",
      "index.navigation_body":
        "Move between products, history and settings without losing your workspace. English and Arabic support the same everyday workflows.",
      "index.navigation_title": "Keep your place",
      "index.offline_accounts":
        "No Cave account, Cloud or online shop required",
      "index.offline_badge": "No online activation",
      "index.offline_body":
        "Your operational data lives on your computer. Start with the essential tools and the local access mode that suits your shop.",
      "index.offline_catalog":
        "No artificial local product or customer count cap",
      "index.offline_team": "Owner plus one employee",
      "index.offline_title": "Free offline workspace",
      "index.offline_work": "Sales, stock, dues, returns and local backups",
      "index.release_note":
        "Private beta access is being prepared. Contact us to discuss your shop and equipment.",
      "index.tools_backup": "Backups in your hands",
      "index.tools_backup_body":
        "Create a full ZIP backup with local records, images and summaries. Review a backup before restoring, and keep a separate copy somewhere safe.",
      "index.tools_balances": "Balances that stay clear",
      "index.tools_balances_body":
        "Keep partial payments and customer dues attached to the saved sale. Record later collections without rewriting the original receipt.",
      "index.tools_checkout": "A clear, quick checkout",
      "index.tools_checkout_body":
        "Scan barcodes, find products and review the sale before recording cash, card or wallet payments handled outside the app.",
      "index.tools_eyebrow": "Built around the work you do",
      "index.tools_inventory": "Stock you can follow",
      "index.tools_inventory_body":
        "Manage products, count stock and review movements. Returns can restock the original items with a recorded reason.",
      "index.tools_reports": "History worth keeping",
      "index.tools_reports_body":
        "Find saved receipts, returns and expenses. Recorded currency and precision stay visible, while missing financial evidence is shown clearly.",
      "index.tools_staff": "A local team, with roles",
      "index.tools_staff_body":
        "The free offline edition includes the owner and one employee. Choose Open shop, local PIN or password access, with owner controls for sensitive actions.",
      "index.tools_title": "A complete local working day.",
      "index.version_loading": "Release feed: loading…",
      "nav.downloads": "Beta access",
      "nav.editions": "Editions",
      "nav.privacy": "Privacy",
      "nav.screenshots": "Screenshots",
      "nav.support": "Support",
      "nav.terms": "Terms",
      "priv.contact_text": "For privacy questions, contact:",
      "priv.contact_title": "Contact",
      "priv.d1": "Products, customers, and sales data entered by your team.",
      "priv.d2":
        "User account information for access control inside your local app.",
      "priv.d3":
        "Operational settings such as backup preferences and receipt configuration.",
      "priv.data_title": "Data we process",
      "priv.diagnostics":
        "When cloud sync is enabled, basic till diagnostics include operating system and version, app and runtime versions, processor count, language, timezone, clock health, and sync status. These help diagnose synchronization problems.",
      "priv.h1": "Privacy Policy",
      "priv.intro":
        "Cave POS Desktop is an offline-first application. Your business data is stored locally on your own device, and you control backups and restores.",
      "priv.meta_desc":
        "Privacy policy for Cave POS Desktop. Learn how your business data is stored locally and what data we process.",
      "priv.meta_title": "Privacy Policy | Cave POS",
      "priv.s1": "Use strong owner credentials and rotate passwords regularly.",
      "priv.s2": "Store recovery keys offline in a secure location.",
      "priv.s3":
        "Keep encrypted backups and protect host machines with OS-level security.",
      "priv.security_title": "Security",
      "priv.sharing_desc":
        "Cloud sync is optional. A linked shop sends its synced business records, shop settings and till diagnostics to Cave services. Local selling works offline. You control exports, backups, printing and shared files.",
      "priv.sharing_title": "Data sharing",
      "priv.updated": "Last updated: 2026-02-16",
      "screens.close": "Close screenshot",
      "screens.dashboard": "An overview of your shop",
      "screens.display": "The customer display, facing your customer",
      "screens.lead":
        "Explore Cave POS in Light, Dark and Black, with sample data.",
      "screens.open": "Enlarge screenshot",
      "screens.pos": "A clear workspace for checkout",
      "screens.products": "Your products and stock in one place",
      "screens.title": "Take a look inside the desktop app.",
      "sup.b1": "Create a manual backup from Settings > Backup & Restore.",
      "sup.b2": "Capture the app version from the login or settings footer.",
      "sup.b3":
        "Note your OS version and the exact steps to reproduce the issue.",
      "sup.before_title": "Before contacting support",
      "sup.c1": "Check for updates from Settings > Others > Check for Updates.",
      "sup.c2": "Use the Owner Recovery Key flow when credentials are lost.",
      "sup.c3":
        "Verify printer fallback output if a thermal printer is unavailable.",
      "sup.capacity_body":
        "There is no artificial local product or customer count cap in the free offline edition. Performance still depends on hardware, data and workflow; capacity is not a speed guarantee.",
      "sup.capacity_title": "Free offline and optional online services",
      "sup.cloud_body":
        "Optional Cloud plans, subscriptions and payments are being prepared separately. The free offline workspace does not need them, and paid activation is not available here.",
      "sup.cloud_title": "What is the Cave Cloud status?",
      "sup.common_title": "Common actions",
      "sup.display_body":
        "Share the exact model, connection and operating system with Cave. Physical printers, additional displays and other desktop platforms require their own compatibility checks.",
      "sup.display_title": "What about screens and printers?",
      "sup.h1": "Support",
      "sup.intro": "For technical help, email",
      "sup.local_body":
        "No. The free offline edition needs no online account or subscription. The owner and one employee work locally; Open shop, PIN and password modes are local access choices.",
      "sup.local_title": "Do I need an online account?",
      "sup.meta_desc":
        "Get technical support for Cave POS Desktop. Troubleshooting steps, common actions, update instructions, and contact information.",
      "sup.meta_title":
        "Cave POS Support: Troubleshooting, Updates and Contact",
      "sup.notes_desc":
        "The saved update feed describes earlier app versions. Contact Cave for information about the upcoming private beta.",
      "sup.notes_title": "Release notes",
      "sup.open_manifest": "View saved feed metadata",
      "sup.payment_body":
        "No. The till records cash, card or wallet transactions completed outside the app. Confirm the actual payment separately before recording it.",
      "sup.payment_title": "Does recording a payment move money?",
      "sup.recovery_body":
        "Use the recovery key from local setup and keep it separate from the computer. Contact Cave if you need help reviewing recovery; resetting a Cave online password does not reset local credentials.",
      "sup.recovery_title": "What if I lose local access?",
      "terms.contact_text": "For legal inquiries, contact:",
      "terms.contact_title": "Contact",
      "terms.disclaimer_desc":
        'The software is provided "as is" without warranties of uninterrupted operation. Maintain regular backups and test upgrades before production rollout.',
      "terms.disclaimer_title": "Disclaimer",
      "terms.h1": "Terms of Service",
      "terms.liability_desc":
        "To the maximum extent permitted by law, Cave is not liable for indirect or consequential losses arising from use of the software.",
      "terms.liability_title": "Liability",
      "terms.license_desc":
        "Unless stated otherwise in a separate agreement, the software is provided under a proprietary license and may not be redistributed, reverse engineered, or resold without written permission from Cave.",
      "terms.license_title": "License",
      "terms.meta_desc":
        "Terms of service for Cave POS Desktop. Understand your rights, license, and responsibilities when using Cave POS.",
      "terms.meta_title": "Terms of Service | Cave POS",
      "terms.support_desc":
        "Update availability and support response times may vary based on your plan or agreement with Cave.",
      "terms.support_title": "Support and updates",
      "terms.updated": "Last updated: 2026-02-16",
      "terms.use_desc":
        "Cave POS Desktop is provided for lawful business operations. You are responsible for your data, regulatory compliance, and deployment environment.",
      "terms.use_title": "Use of software",
    },
    ar: {
      "brand.cave": "كهف",
      "brand.name": "نقطة مبيع كهف",
      "brand.poweredBy": "مدعوم من",
      "brand.shops": "متاجر كهف",
      "display.cta": "ناقش تجهيزاتك",
      "display.eyebrow": "معاينة شاشة إضافية",
      "display.lead":
        "عاين عرضاً للزبون يوضّح المشتريات والإجمالي والباقي. تواصل معنا للتحقق من توافق شاشتك أو جهازك اللوحي قبل الاستخدام.",
      "display.p1":
        "عرض مخصّص للزبون، منفصل عن تفاصيل التكلفة والمخزون الخاصة بالموظفين.",
      "display.p2": "تخطيطات بالعربية والإنجليزية، بمظاهر فاتحة وداكنة وسوداء.",
      "display.p3": "ناقش تجهيزات الشاشة والطابعة قبل التخطيط للاستخدام.",
      "display.title": "امنح الزبائن رؤية أوضح.",
      "dl.beta_note":
        "لا يتوفر ملف تثبيت عام جديد على هذه الصفحة بعد. تواصل مع كهف بشأن النسخة التجريبية الخاصة.",
      "dl.contact": "ناقش إتاحة النسخة التجريبية",
      "dl.feed_desc":
        "معلومات تحديث محفوظة لإصدارات سابقة من البرنامج، ولا تصف النسخة التجريبية الخاصة القادمة.",
      "dl.feed_title": "معلومات الإصدارات السابقة",
      "dl.h1": "النسخة التجريبية والأنظمة",
      "dl.lead":
        "يجري تحضير الإصدار المجاني التالي دون إنترنت لنسخة تجريبية خاصة. أخبرنا عن متجرك وتجهيزاتك لمناقشة الإتاحة.",
      "dl.linux": "Linux",
      "dl.linux_desc": "لا يتوفر إصدار Linux هنا.",
      "dl.macos": "macOS",
      "dl.macos_desc":
        "تُختبر النسخة التجريبية الخاصة على macOS. حزم الاختبار المحلية ليست ملفات تثبيت موثّقة من Apple.",
      "dl.meta_desc":
        "حالة النسخة التجريبية الخاصة من نقطة مبيع كهف، ومعلومات الأنظمة، وكيفية مناقشة متجرك مع كهف.",
      "dl.meta_title": "إتاحة النسخة التجريبية من نقطة مبيع كهف",
      "dl.pending": "قيد التحضير",
      "dl.windows": "Windows",
      "dl.windows_desc":
        "تُعلن إتاحة Windows بعد إعداد نسخته واختبارها على جهاز فعلي.",
      "footer.rights": "كهف. جميع الحقوق محفوظة.",
      "index.beta_tag": "نسخة تجريبية خاصة قيد التحضير",
      "index.btn_download": "تعرّف إلى المزايا",
      "index.btn_support": "اسأل عن النسخة التجريبية",
      "index.cloud_badge": "اختياري · قيد التحضير",
      "index.cloud_body":
        "تجمع سحابة كهف إدارة الخطط والاشتراكات والمدفوعات. يجري تحضيرها بشكل مستقل؛ ولا تتوفر خطط مدفوعة هنا.",
      "index.cloud_identity": "حسابات كهف هي وسيلة الدخول الوحيدة عبر الإنترنت",
      "index.cloud_no_store": "دون رفع تلقائي للكتالوج أو إنشاء واجهة متجر",
      "index.cloud_records":
        "سجلات الاشتراكات منفصلة عن بيانات التشغيل المحلية",
      "index.cloud_staff": "سعة إضافية مدفوعة للموظفين قيد التحضير",
      "index.cloud_title": "سحابة كهف، بشكل مستقل",
      "index.editions_eyebrow": "الأساس المجاني دون إنترنت أولاً",
      "index.editions_lead":
        "لا يتطلب الإصدار المجاني دون إنترنت حساباً أو اشتراكاً. خدمات سحابة كهف الاختيارية منفصلة عن العمل اليومي عند الكاشير.",
      "index.editions_title": "الاتصال خيارك. والعمل يبقى محلياً.",
      "index.eyebrow": "نقطة مبيع مكتبية مستقلة",
      "index.family_body":
        "متاجر كهف منتج مستقل للمتاجر الإلكترونية. لا تتطلب نقطة مبيع كهف حساباً في متاجر كهف أو اشتراكاً فيها أو قاعدة بيانات أعمال متزامنة.",
      "index.family_cta": "تعرّف إلى متاجر كهف",
      "index.family_title": "من عائلة كهف. مفيد بشكل مستقل.",
      "index.h1": "متجرك جاهز ليوم جديد.",
      "index.lead":
        "من أول باركود إلى آخر إيصال، اجمع البيع والمخزون وأرصدة الزبائن في مساحة محلية واحدة. تعمل أساسيات البيع دون حساب أو إنترنت.",
      "index.local_security_body":
        "استخدم المتجر المفتوح أو PIN أو كلمة مرور. المالك والموظفون المحليون مستقلون عن حساب كهف عبر الإنترنت؛ احفظ مفتاح الاسترداد بأمان.",
      "index.local_security_title": "طريقة الدخول المحلية، باختيارك",
      "index.maintenance_body":
        "عاين الإيصالات المؤهلة المدفوعة، واحفظ النسخة والملخص، ثم أكّد الأرشفة. لا تُحذف ديون الزبائن أو المخزون بصمت.",
      "index.maintenance_title": "راجع قبل الأرشفة",
      "index.meta_desc":
        "مساحة عمل مكتبية مستقلة للبيع والمخزون وأرصدة الزبائن والنسخ الاحتياطية المحلية. تعرّف إلى الإصدار المجاني دون إنترنت والنسخة التجريبية الخاصة القادمة.",
      "index.meta_title": "نقطة مبيع كهف — متجرك، دون إنترنت",
      "index.navigation_body":
        "تنقّل بين المنتجات والسجل والإعدادات دون أن تفقد مساحة عملك. تدعم العربية والإنجليزية سير العمل اليومي نفسه.",
      "index.navigation_title": "احتفظ بمكانك",
      "index.offline_accounts":
        "دون إلزام بحساب كهف أو السحابة أو متجر إلكتروني",
      "index.offline_badge": "دون تفعيل عبر الإنترنت",
      "index.offline_body":
        "تعيش بيانات التشغيل على جهازك. ابدأ بالأدوات الأساسية وطريقة الدخول المحلية التي تناسب متجرك.",
      "index.offline_catalog": "دون حد عددي مصطنع للمنتجات أو الزبائن المحليين",
      "index.offline_team": "المالك وموظف واحد",
      "index.offline_title": "مساحة عمل مجانية دون إنترنت",
      "index.offline_work":
        "المبيعات والمخزون والديون والمرتجعات والنسخ المحلية",
      "index.release_note":
        "نعمل على إتاحة نسخة تجريبية خاصة. تواصل معنا لمناقشة متجرك وتجهيزاتك.",
      "index.tools_backup": "نسخ احتياطية بين يديك",
      "index.tools_backup_body":
        "أنشئ نسخة ZIP كاملة بالسجلات المحلية والصور والملخصات. راجع النسخة قبل الاستعادة، واحتفظ بنسخة منفصلة في مكان آمن.",
      "index.tools_balances": "أرصدة واضحة",
      "index.tools_balances_body":
        "احتفظ بالدفع الجزئي وديون الزبائن مرتبطة بالبيع المحفوظ. سجّل التحصيل لاحقاً دون إعادة كتابة الإيصال الأصلي.",
      "index.tools_checkout": "بيع واضح وسريع",
      "index.tools_checkout_body":
        "امسح الباركود، وابحث عن المنتجات، وراجع البيع قبل تسجيل النقد أو مدفوعات البطاقة والمحفظة المنفّذة خارج البرنامج.",
      "index.tools_eyebrow": "مصمّم للعمل اليومي",
      "index.tools_inventory": "مخزون تستطيع متابعته",
      "index.tools_inventory_body":
        "أدر المنتجات، وعدّ المخزون، وراجع حركته. تتيح المرتجعات إعادة القطع إلى المخزون مع حفظ السبب.",
      "index.tools_reports": "سجل يستحق الاحتفاظ به",
      "index.tools_reports_body":
        "ابحث في الإيصالات والمرتجعات والمصاريف. تبقى العملة والدقّة المسجّلتان واضحتين، وتظهر البيانات المالية الناقصة بصراحة.",
      "index.tools_staff": "فريق محلي بصلاحيات واضحة",
      "index.tools_staff_body":
        "يشمل الإصدار المجاني دون إنترنت المالك وموظفاً واحداً. اختر المتجر المفتوح أو PIN محلياً أو كلمة مرور، مع تحكّم المالك بالإجراءات الحساسة.",
      "index.tools_title": "يوم عمل كامل، محلياً.",
      "index.version_loading": "سجل الإصدارات: جارٍ التحميل…",
      "nav.downloads": "النسخة التجريبية",
      "nav.editions": "الإصدارات",
      "nav.privacy": "الخصوصية",
      "nav.screenshots": "صور البرنامج",
      "nav.support": "الدعم",
      "nav.terms": "الشروط",
      "priv.contact_text": "لأسئلة الخصوصية، تواصل معنا:",
      "priv.contact_title": "التواصل",
      "priv.d1": "بيانات المنتجات والزبائن والمبيعات التي يدخلها فريقك.",
      "priv.d2":
        "معلومات حسابات المستخدمين للتحكم في الوصول داخل التطبيق المحلي.",
      "priv.d3":
        "إعدادات التشغيل مثل تفضيلات النسخ الاحتياطي وتكوين الإيصالات.",
      "priv.data_title": "البيانات التي نعالجها",
      "priv.diagnostics":
        "عند تفعيل المزامنة السحابية، تشمل معلومات الجهاز الأساسية نظام التشغيل وإصداره، وإصداري البرنامج وبيئة التشغيل، وعدد المعالجات، واللغة، والمنطقة الزمنية، وسلامة الساعة وحالة المزامنة. تساعد هذه المعلومات في تشخيص مشاكل المزامنة.",
      "priv.h1": "سياسة الخصوصية",
      "priv.intro":
        "نقطة مبيع كهف المكتبية تطبيق يعمل دون الإنترنت أولاً. يتم تخزين بيانات عملك محلياً على جهازك، وأنت من يتحكم في النسخ الاحتياطية والاستعادة.",
      "priv.meta_desc":
        "سياسة الخصوصية لنقطة مبيع كهف المكتبية. تعرّف على كيفية تخزين بيانات عملك محلياً والبيانات التي نعالجها.",
      "priv.meta_title": "سياسة الخصوصية | نقطة مبيع كهف",
      "priv.s1":
        "استخدم بيانات اعتماد قوية للمالك وقم بتغيير كلمات المرور بانتظام.",
      "priv.s2": "احتفظ بمفاتيح الاسترداد دون اتصال في موقع آمن.",
      "priv.s3":
        "احتفظ بنسخ احتياطية مشفرة واحمِ الأجهزة المضيفة بأمان نظام التشغيل.",
      "priv.security_title": "الأمان",
      "priv.sharing_desc":
        "المزامنة السحابية اختيارية. يرسل المتجر المرتبط سجلات العمل التي تتم مزامنتها وإعدادات المتجر ومعلومات التشخيص إلى خدمات كهف. يعمل البيع المحلي دون إنترنت، وتتحكم أنت بالتصدير والنسخ الاحتياطية والطباعة ومشاركة الملفات.",
      "priv.sharing_title": "مشاركة البيانات",
      "priv.updated": "آخر تحديث: 2026-02-16",
      "screens.close": "إغلاق الصورة",
      "screens.dashboard": "نظرة عامة على متجرك",
      "screens.display": "شاشة الزبون أمام زبونك",
      "screens.lead":
        "شاهد نقطة مبيع كهف بالأوضاع الفاتح والداكن والأسود، ببيانات تجريبية.",
      "screens.open": "تكبير الصورة",
      "screens.pos": "مساحة واضحة لإتمام البيع",
      "screens.products": "منتجاتك ومخزونك في مكان واحد",
      "screens.title": "تعرّف على برنامج نقطة مبيع من الداخل.",
      "sup.b1":
        "أنشئ نسخة احتياطية يدوية من الإعدادات > النسخ الاحتياطي والاستعادة.",
      "sup.b2": "احصل على إصدار التطبيق من تذييل تسجيل الدخول أو الإعدادات.",
      "sup.b3":
        "سجّل إصدار نظام التشغيل والخطوات الدقيقة لإعادة إنتاج المشكلة.",
      "sup.before_title": "قبل التواصل مع الدعم",
      "sup.c1": "تحقق من التحديثات من الإعدادات > أخرى > التحقق من التحديثات.",
      "sup.c2": "استخدم تدفق مفتاح استرداد المالك عند فقدان بيانات الاعتماد.",
      "sup.c3":
        "تحقق من مخرجات الطابعة البديلة إذا كانت الطابعة الحرارية غير متاحة.",
      "sup.capacity_body":
        "لا يوجد حد عددي مصطنع للمنتجات أو الزبائن في الإصدار المحلي المجاني. يعتمد الأداء على الجهاز والبيانات وسير العمل؛ السعة ليست ضماناً للسرعة.",
      "sup.capacity_title":
        "العمل المجاني دون إنترنت والخدمات المتصلة الاختيارية",
      "sup.cloud_body":
        "يجري تحضير خطط السحابة والاشتراكات والمدفوعات الاختيارية بشكل مستقل. لا تحتاج إليها مساحة العمل المجانية دون إنترنت، ولا يتوفر التفعيل المدفوع هنا.",
      "sup.cloud_title": "ما حالة سحابة كهف؟",
      "sup.common_title": "الإجراءات الشائعة",
      "sup.display_body":
        "شارك كهف بطراز الجهاز وطريقة اتصاله ونظام التشغيل. تتطلب الطابعات الفعلية والشاشات الإضافية والأنظمة الأخرى اختبارات توافق مستقلة.",
      "sup.display_title": "ماذا عن الشاشات والطابعات؟",
      "sup.h1": "الدعم",
      "sup.intro": "للمساعدة التقنية، راسلنا على",
      "sup.local_body":
        "لا. لا يتطلب الإصدار المجاني دون إنترنت حساباً أو اشتراكاً عبر الإنترنت. يعمل المالك وموظف واحد محلياً؛ والمتجر المفتوح وPIN وكلمة المرور خيارات دخول محلية.",
      "sup.local_title": "هل أحتاج إلى حساب عبر الإنترنت؟",
      "sup.meta_desc":
        "احصل على الدعم التقني لنقطة مبيع كهف المكتبية. خطوات استكشاف الأخطاء والإجراءات الشائعة وتعليمات التحديث ومعلومات التواصل.",
      "sup.meta_title":
        "دعم نقطة مبيع كهف: استكشاف الأخطاء والتحديثات والتواصل",
      "sup.notes_desc":
        "يصف سجل التحديثات المحفوظ إصدارات سابقة. تواصل مع كهف لمعرفة المزيد عن النسخة التجريبية الخاصة القادمة.",
      "sup.notes_title": "ملاحظات الإصدار",
      "sup.open_manifest": "اعرض بيانات السجل المحفوظة",
      "sup.payment_body":
        "لا. تسجّل نقطة المبيع النقد أو معاملات البطاقة والمحفظة المنفّذة خارج البرنامج. تحقّق من الدفع الفعلي بشكل مستقل قبل تسجيله.",
      "sup.payment_title": "هل تسجيل دفعة ينقل الأموال؟",
      "sup.recovery_body":
        "استخدم مفتاح الاسترداد من الإعداد المحلي واحتفظ به منفصلاً عن الجهاز. تواصل مع كهف للمساعدة في مراجعة الاسترداد؛ لا تعيد كلمة مرور كهف عبر الإنترنت ضبط بيانات الدخول المحلية.",
      "sup.recovery_title": "ماذا لو فقدت الدخول المحلي؟",
      "terms.contact_text": "للاستفسارات القانونية، تواصل معنا:",
      "terms.contact_title": "التواصل",
      "terms.disclaimer_desc":
        'يُقدَّم البرنامج "كما هو" بدون ضمانات للتشغيل المتواصل. احتفظ بنسخ احتياطية منتظمة واختبر الترقيات قبل النشر الإنتاجي.',
      "terms.disclaimer_title": "إخلاء المسؤولية",
      "terms.h1": "شروط الخدمة",
      "terms.liability_desc":
        "إلى أقصى حد يسمح به القانون، لا تتحمل كهف المسؤولية عن الخسائر غير المباشرة أو التبعية الناجمة عن استخدام البرنامج.",
      "terms.liability_title": "المسؤولية القانونية",
      "terms.license_desc":
        "ما لم يُنص على خلاف ذلك في اتفاقية منفصلة، يُقدَّم البرنامج بموجب ترخيص خاص ولا يمكن إعادة توزيعه أو هندسته عكسياً أو بيعه دون إذن كتابي من كهف.",
      "terms.license_title": "الترخيص",
      "terms.meta_desc":
        "شروط الخدمة لنقطة مبيع كهف المكتبية. افهم حقوقك وترخيصك ومسؤولياتك عند استخدام نقطة مبيع كهف.",
      "terms.meta_title": "شروط الخدمة | نقطة مبيع كهف",
      "terms.support_desc":
        "قد تتفاوت توافر التحديثات وأوقات استجابة الدعم بناءً على خطتك أو اتفاقيتك مع كهف.",
      "terms.support_title": "الدعم والتحديثات",
      "terms.updated": "آخر تحديث: 2026-02-16",
      "terms.use_desc":
        "يُقدَّم نقطة مبيع كهف المكتبية للعمليات التجارية المشروعة. أنت مسؤول عن بياناتك والامتثال التنظيمي وبيئة النشر.",
      "terms.use_title": "استخدام البرنامج",
    },
  };

  let fetchedVersion = null; // null = loading | false = unavailable | string = "1.2.3"

  /* ─────────────────────────────────────────────────────
     Version label
  ───────────────────────────────────────────────────── */
  function renderVersionLabel() {
    const el = document.getElementById("latest-version-label");
    if (!el) return;
    const lang = document.documentElement.lang || "en";
    if (fetchedVersion === null) {
      el.textContent =
        T[lang]["index.version_loading"] || T.en["index.version_loading"];
    } else if (fetchedVersion === false) {
      el.textContent =
        lang === "ar" ? "سجل الإصدارات: غير متاح" : "Release feed: unavailable";
    } else {
      el.textContent =
        lang === "ar"
          ? `سجل الإصدارات: v${fetchedVersion}`
          : `Release feed: v${fetchedVersion}`;
    }
  }

  const latestLabel = document.getElementById("latest-version-label");
  if (latestLabel) {
    const controller = new AbortController();
    const timeout = setTimeout(() => controller.abort(), 8000);
    fetch("/updates/latest.json", {
      cache: "no-store",
      signal: controller.signal,
    })
      .then((res) => {
        if (!res.ok) throw new Error(`HTTP ${res.status}`);
        return res.json();
      })
      .then((data) => {
        fetchedVersion =
          typeof data.version === "string" &&
          /^\d+\.\d+\.\d+(?:[-+][0-9A-Za-z.-]+)*$/.test(data.version.trim())
            ? data.version.trim()
            : false;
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
  document.querySelectorAll(".js-year").forEach((el) => {
    el.textContent = year;
  });

  /* ─────────────────────────────────────────────────────
     Apply language
  ───────────────────────────────────────────────────── */
  function applyLang(lang) {
    lang = /^ar(?:[-_]|$)/i.test(lang || "") ? "ar" : "en";
    const t = T[lang] || T.en;
    const isRTL = lang === "ar";

    document.documentElement.lang = lang;
    document.documentElement.dir = isRTL ? "rtl" : "ltr";

    /* visible text nodes + <title> */
    document.querySelectorAll("[data-i18n]").forEach((el) => {
      const val = t[el.dataset.i18n];
      if (val !== undefined) {
        if (el.tagName === "TITLE") {
          document.title = val;
        } else {
          el.textContent = val;
        }
      }
    });

    /* meta[content] attributes — description, og:*, twitter:* */
    document.querySelectorAll("[data-i18n-content]").forEach((el) => {
      const val = t[el.dataset.i18nContent];
      if (val !== undefined) el.setAttribute("content", val);
    });

    /* img[alt] attributes */
    document.querySelectorAll("[data-i18n-alt]").forEach((el) => {
      const val = t[el.dataset.i18nAlt];
      if (val !== undefined) el.setAttribute("alt", val);
    });

    /* version label */
    renderVersionLabel();
    applyScreenshots();
    document.querySelectorAll("[data-i18n-label]").forEach((element) => {
      element.setAttribute("aria-label", t[element.dataset.i18nLabel]);
    });
    document.querySelectorAll(".screenshot-open").forEach((button) => {
      button.setAttribute(
        "aria-label",
        `${t["screens.open"]}: ${button.querySelector("img").alt}`,
      );
    });
    if (screenshotDialog?.open) updateScreenshot();

    updateNavigationLanguage(isRTL);

    /* lang toggle label: show the OTHER language name */
    const btn = document.getElementById("lang-toggle");
    if (btn) {
      btn.textContent = isRTL ? "English" : "العربية";
      if (btn.classList.contains("landing-language")) {
        const otherLanguage = isRTL ? "en" : "ar";
        btn.href = isRTL ? "/" : "/ar";
        btn.lang = otherLanguage;
        btn.hreflang = otherLanguage;
        btn.setAttribute("aria-label", isRTL ? "Switch to English" : "التبديل إلى العربية");
      }
    }

    try {
      localStorage.setItem("cave-pos-lang", lang);
    } catch (_) {
      /* Private mode. */
    }
    renderThemeButton();
  }

  /* ─────────────────────────────────────────────────────
     Theme: light, dark, black or auto
  ───────────────────────────────────────────────────── */
  const THEMES = ["light", "dark", "black", "auto"];
  const THEME_NAMES = {
    en: { light: "Light", dark: "Dark", black: "Black", auto: "System" },
    ar: { light: "فاتح", dark: "داكن", black: "أسود", auto: "النظام" },
  };
  const THEME_ICONS = {
    light:
      '<svg viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="1.7" stroke-linecap="round" aria-hidden="true"><circle cx="12" cy="12" r="4"/><path d="M12 2v2m0 16v2M2 12h2m16 0h2M5 5l1.4 1.4m11.2 11.2L19 19M5 19l1.4-1.4M17.6 6.4 19 5"/></svg>',
    dark: '<svg viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="1.7" stroke-linejoin="round" aria-hidden="true"><path d="M20.8 13.2A9 9 0 0 1 10.8 3.2 9 9 0 1 0 20.8 13.2Z"/></svg>',
    black:
      '<svg viewBox="0 0 24 24" fill="currentColor" stroke="currentColor" stroke-width="1.7" aria-hidden="true"><circle cx="12" cy="12" r="8"/></svg>',
    auto: '<svg viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="1.7" stroke-linecap="round" stroke-linejoin="round" aria-hidden="true"><rect x="3" y="4" width="18" height="12" rx="2"/><path d="M8 20h8M12 16v4"/></svg>',
  };
  /* The visitor's choice (auto until they pick) and the platform's default
     dark theme (an admin setting, cached on this device). */
  function themeChoice() {
    try {
      const saved = localStorage.getItem("cave-pos-theme");
      return THEMES.includes(saved) ? saved : "auto";
    } catch (_) {
      return "auto";
    }
  }
  function platformDarkTheme() {
    try {
      return localStorage.getItem("cave-pos-default-dark") === "black"
        ? "black"
        : "dark";
    } catch (_) {
      return "dark";
    }
  }
  function shownTheme() {
    return document.documentElement.dataset.shown || "light";
  }
  function applyTheme() {
    window.cavePosTheme.apply(
      window.cavePosTheme.resolve(themeChoice(), platformDarkTheme()),
    );
    applyScreenshots();
    renderThemeButton();
  }
  /* Reference pixels in the three unchanged 1672 x 941 device photographs.
     Screen corners are TL, TR, BR, BL; the small overscan remains inside the
     bezel. Foreground polygons follow only the fingertip over the display. */
  const HERO_SCENES = {
    light: {
      photo: "/assets/images/cave-pos-owner-pov-light-227f57d7fe7b.webp",
      quad: [[689.8,135.2],[1392,135.2],[1414.5,566.5],[675,563]],
      foreground: [[1236,550],[1241,550],[1245,552],[1249,554],[1255,556],[1258,558],[1260,560],[1262,562],[1267,564],[1270,566],[1273,568],[1435,810],[1600,941],[1230,941],[1215,650],[1234,575],[1232,568],[1230,566],[1230,564],[1229,562],[1229,560],[1229,558],[1230,556],[1231,554],[1232,552]],
    },
    dark: {
      photo: "/assets/images/cave-pos-owner-pov-dark-ed1759951fe0.webp",
      quad: [[689.5,134],[1393,134],[1418,569],[675,565]],
      foreground: [[1235,551],[1242,551],[1248,554],[1256,558],[1261,562],[1270,566],[1273,568],[1435,810],[1600,941],[1230,941],[1215,650],[1234,575],[1232,568],[1231,566],[1230,562],[1230,558],[1232,554]],
    },
    black: {
      photo: "/assets/images/cave-pos-owner-pov-black-2ad689f067d8.webp",
      quad: [[689.5,134],[1393,134],[1418,570],[675,569]],
      foreground: [[1237,551],[1240,551],[1246,554],[1255,558],[1259,562],[1269,566],[1271,568],[1435,810],[1600,941],[1230,941],[1215,650],[1234,575],[1231,568],[1230,566],[1230,562],[1230,558],[1232,554]],
    },
  };
  // Solve the eight projective coefficients from the actual capture rectangle.
  function screenMatrix(quad) {
    const corners = [[0,0],[1440,0],[1440,900],[0,900]];
    const rows = [];
    corners.forEach(([x,y], index) => {
      const [u,v] = quad[index];
      rows.push([x,y,1,0,0,0,-u*x,-u*y,u]);
      rows.push([0,0,0,x,y,1,-v*x,-v*y,v]);
    });
    for (let column=0; column<8; column++) {
      let pivot=column;
      for (let row=column+1; row<8; row++) if (Math.abs(rows[row][column]) > Math.abs(rows[pivot][column])) pivot=row;
      [rows[column],rows[pivot]]=[rows[pivot],rows[column]];
      const divisor=rows[column][column];
      for (let item=column; item<=8; item++) rows[column][item]/=divisor;
      for (let row=0; row<8; row++) if (row!==column) {
        const factor=rows[row][column];
        for (let item=column; item<=8; item++) rows[row][item]-=factor*rows[column][item];
      }
    }
    const [a,b,c,d,e,f,g,h]=rows.map(row=>row[8]);
    return `matrix3d(${[a,d,0,g,b,e,0,h,0,0,1,0,c,f,0,1].join(",")})`;
  }
  let heroScene;
  function updateHeroScene() {
    if (!heroScene) return;
    const theme=shownTheme();
    const scene=HERO_SCENES[theme];
    const bounds=heroScene.getBoundingClientRect();
    const scale=Math.max(bounds.width/1672,bounds.height/941);
    const mobile=window.matchMedia("(max-width:899.95px)").matches;
    const left=(bounds.width-1672*scale)*(mobile ? .78 : .5);
    const top=(bounds.height-941*scale)*(mobile ? .28 : .48);
    const canvas=heroScene.querySelector(".hero-scene__canvas");
    canvas.style.transform=`translate(${left}px,${top}px) scale(${scale})`;
    heroScene.querySelector(".hero-scene__screen-mask").setAttribute("style",`transform:${screenMatrix(scene.quad)};`);
    heroScene.querySelector(".hero-scene__foreground").style.clipPath=`polygon(${scene.foreground.map(point=>point.map(value=>value+"px").join(" ")).join(",")})`;
    heroScene.dataset.sceneTheme=theme;
    heroScene.dataset.positioned="true";
  }
  function initHeroScene() {
    heroScene=document.querySelector(".hero-scene");
    if (!heroScene) return;
    const screen=heroScene.querySelector(".hero-scene__screen");
    const ready=()=>{heroScene.dataset.screenReady=String(screen.complete && screen.naturalWidth===1440);};
    screen.addEventListener("load",ready);
    screen.addEventListener("error",()=>{heroScene.dataset.screenReady="false";});
    new ResizeObserver(updateHeroScene).observe(heroScene);
    window.addEventListener("resize",updateHeroScene);
    window.cavePosHeroScene={width:1672,height:941,screenWidth:1440,screenHeight:900,scenes:HERO_SCENES};
    updateHeroScene();
    ready();
  }
  /* Every actual screenshot follows the active language and theme. */
  function applyScreenshots() {
    const lang = document.documentElement.lang === "ar" ? "ar" : "en";
    const theme = shownTheme();
    document.querySelectorAll("[data-screenshot]").forEach((image) => {
      const revision = "?v=screens-20261119";
      const source = `/assets/screenshots/${image.dataset.screenshot}-${lang}-${theme}.webp${revision}`;
      if (image.classList.contains("hero-scene__screen") && image.getAttribute("src") !== source)
        heroScene.dataset.screenReady = "false";
      image.src = source;
    });
    updateHeroScene();
    if (typeof screenshotDialog !== "undefined" && screenshotDialog?.open)
      updateScreenshot();
  }
  function renderThemeButton() {
    const button = document.getElementById("theme-toggle");
    if (!button) return;
    const lang = document.documentElement.lang === "ar" ? "ar" : "en";
    const choice = themeChoice();
    const names = THEME_NAMES[lang];
    button.innerHTML = THEME_ICONS[choice];
    button.setAttribute(
      "aria-label",
      lang === "ar" ? `المظهر: ${names[choice]}` : `Theme: ${names[choice]}`,
    );
    button.removeAttribute("aria-pressed");
    button.title = button.getAttribute("aria-label");
    if (typeof renderThemeMenu === "function") renderThemeMenu();
  }
  /* The theme button opens a menu of the four choices, like the Cave Shops
     website: Light, Dark, Black, System. */
  function chooseTheme(next) {
    try {
      localStorage.setItem("cave-pos-theme", next);
    } catch (_) {
      /* Private mode. */
    }
    // Storage may be blocked: still show the pick for this visit.
    window.cavePosTheme.apply(
      window.cavePosTheme.resolve(next, platformDarkTheme()),
    );
    applyScreenshots();
    renderThemeButton();
    renderThemeMenu();
  }
  const themeButton = document.getElementById("theme-toggle");
  let themeMenu = null;
  function closeThemeMenu(focusButton) {
    if (!themeMenu || themeMenu.hidden) return;
    themeMenu.hidden = true;
    themeButton.setAttribute("aria-expanded", "false");
    if (focusButton) themeButton.focus();
  }
  function renderThemeMenu() {
    if (!themeMenu) return;
    const lang = document.documentElement.lang === "ar" ? "ar" : "en";
    const choice = themeChoice();
    themeMenu.setAttribute("aria-label", lang === "ar" ? "المظهر" : "Theme");
    themeMenu.innerHTML = THEMES.map(
      (name) =>
        `<li role="none"><button type="button" role="menuitemradio" aria-checked="${name === choice}" data-theme-choice="${name}">${THEME_ICONS[name]}<span>${THEME_NAMES[lang][name]}</span><svg class="check" viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="2" stroke-linecap="round" stroke-linejoin="round" aria-hidden="true"><path d="M5 12.5l4.5 4.5L19 7.5"/></svg></button></li>`,
    ).join("");
    themeMenu.querySelectorAll("button").forEach((item) =>
      item.addEventListener("click", () => {
        chooseTheme(item.dataset.themeChoice);
        closeThemeMenu(true);
      }),
    );
  }
  if (themeButton) {
    const wrap = document.createElement("div");
    wrap.className = "theme-menu-wrap";
    themeButton.parentNode.insertBefore(wrap, themeButton);
    wrap.appendChild(themeButton);
    themeMenu = document.createElement("ul");
    themeMenu.className = "theme-menu";
    themeMenu.id = "theme-menu";
    themeMenu.setAttribute("role", "menu");
    themeMenu.hidden = true;
    wrap.appendChild(themeMenu);
    themeButton.setAttribute("aria-haspopup", "menu");
    themeButton.setAttribute("aria-expanded", "false");
    themeButton.setAttribute("aria-controls", "theme-menu");
    renderThemeMenu();
    themeButton.addEventListener("click", () => {
      const opening = themeMenu.hidden;
      themeMenu.hidden = !opening;
      themeButton.setAttribute("aria-expanded", String(opening));
      if (opening)
        (
          themeMenu.querySelector('[aria-checked="true"]') ||
          themeMenu.querySelector("button")
        ).focus();
    });
    document.addEventListener("click", (event) => {
      if (!wrap.contains(event.target)) closeThemeMenu(false);
    });
    wrap.addEventListener("keydown", (event) => {
      if (event.key === "Escape") {
        closeThemeMenu(true);
        return;
      }
      if (event.key !== "ArrowDown" && event.key !== "ArrowUp") return;
      const items = [...themeMenu.querySelectorAll("button")];
      if (themeMenu.hidden || !items.length) return;
      event.preventDefault();
      const at = items.indexOf(document.activeElement);
      items[
        (at + (event.key === "ArrowDown" ? 1 : -1) + items.length) %
          items.length
      ].focus();
    });
  }
  /* Auto follows the device as it changes. */
  try {
    window
      .matchMedia("(prefers-color-scheme: dark)")
      .addEventListener("change", () => {
        if (themeChoice() === "auto") applyTheme();
      });
  } catch (_) {
    /* Old browsers. */
  }
  // Visitor theme preferences remain local; no product-service query is needed.

  /* ─────────────────────────────────────────────────────
     Boot
  ───────────────────────────────────────────────────── */
  const screenshotDialog = document.getElementById("screenshot-dialog");
  let selectedScreenshot = null;
  function updateScreenshot() {
    if (!selectedScreenshot || !screenshotDialog) return;
    const image = screenshotDialog.querySelector("img");
    image.src = selectedScreenshot.src;
    image.alt = selectedScreenshot.alt;
    screenshotDialog.querySelector("figcaption").textContent =
      selectedScreenshot.alt;
  }
  document.querySelectorAll(".screenshot-open").forEach((button) => {
    button.addEventListener("click", () => {
      selectedScreenshot = button.querySelector("img");
      updateScreenshot();
      screenshotDialog.showModal();
    });
  });
  screenshotDialog
    ?.querySelector(".screenshot-close")
    .addEventListener("click", () => screenshotDialog.close());
  screenshotDialog?.addEventListener("click", (event) => {
    if (event.target === screenshotDialog) screenshotDialog.close();
  });
  const navigationToggle = document.querySelector(".nav-toggle");
  const navigation = document.getElementById("site-navigation");
  const compactNavigation = window.matchMedia("(max-width: 900px)");

  function updateNavigationLanguage(isRTL) {
    if (!navigationToggle || !navigation) return;
    const expanded = navigationToggle.getAttribute("aria-expanded") === "true";
    navigationToggle.setAttribute("aria-label", isRTL
      ? (expanded ? "إغلاق قائمة التنقل" : "فتح قائمة التنقل")
      : (expanded ? "Close navigation" : "Open navigation"));
    navigation.setAttribute("aria-label", isRTL ? "التنقل الرئيسي" : "Main navigation");
  }

  if (navigationToggle && navigation) {
    function setNavigationOpen(open) {
      const expanded = compactNavigation.matches && open;
      navigationToggle.setAttribute("aria-expanded", String(expanded));
      navigation.hidden = compactNavigation.matches && !expanded;
      updateNavigationLanguage(document.documentElement.lang === "ar");
    }
    const header = navigationToggle.closest(".site-header");
    header.dataset.disclosure = "";
    navigationToggle.hidden = false;
    setNavigationOpen(false);

    navigationToggle.addEventListener("click", () => setNavigationOpen(navigation.hidden));
    compactNavigation.addEventListener("change", () => {
      const returnFocus = compactNavigation.matches && navigation.contains(document.activeElement);
      setNavigationOpen(false);
      if (returnFocus) navigationToggle.focus();
    });
    document.addEventListener("keydown", (event) => {
      if (event.key !== "Escape" || navigationToggle.getAttribute("aria-expanded") !== "true") return;
      if (!navigation.contains(document.activeElement) && document.activeElement !== navigationToggle) return;
      event.preventDefault();
      setNavigationOpen(false);
      navigationToggle.focus();
    });
    document.addEventListener("click", (event) => {
      if (navigationToggle.contains(event.target)) return;
      if (!navigation.contains(event.target) || event.target.closest("a")) setNavigationOpen(false);
    });
    header.addEventListener("focusout", (event) => {
      if (event.relatedTarget && !header.contains(event.relatedTarget)) setNavigationOpen(false);
    });
  }

  initHeroScene();
  applyLang(document.documentElement.lang);
  renderThemeButton();

  /* ─────────────────────────────────────────────────────
     Toggle
  ───────────────────────────────────────────────────── */
  const langBtn = document.getElementById("lang-toggle");
  if (langBtn) {
    langBtn.addEventListener("click", (event) => {
      if (langBtn.classList.contains("landing-language")) {
        if (event.metaKey || event.ctrlKey || event.shiftKey || event.altKey) return;
        event.preventDefault();
        history.replaceState(null, "", langBtn.getAttribute("href") + location.hash);
      }
      const next = document.documentElement.lang === "ar" ? "en" : "ar";
      applyLang(next);
    });
  }
})();
