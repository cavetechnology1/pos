(() => {
  /* ─────────────────────────────────────────────────────
     Translation dictionary  (EN / AR)
  ───────────────────────────────────────────────────── */
  const T = {
    en: {
      /* nav */
      'nav.downloads': 'Downloads',
      'nav.support': 'Support',
      'nav.privacy': 'Privacy',
      'nav.terms': 'Terms',

      /* brand */
      'brand.name': 'Cave POS',
      'brand.cave': 'Cave',

      /* footer */
      'footer.rights': 'Cave. All rights reserved.',

      /* ── Meta titles & descriptions ── */
      'index.meta_title': 'Cave POS — Offline Desktop Point of Sale',
      'index.meta_desc':
        'Cave POS Desktop is an offline-first point-of-sale system for shops on macOS, Windows, and Linux. Fast checkout, local data, barcode support, and multi-currency display.',
      'dl.meta_title': 'Downloads | Cave POS',
      'dl.meta_desc':
        'Download Cave POS Desktop for macOS, Windows, or Linux. Offline-first point-of-sale app for shops built by Cave.',
      'sup.meta_title': 'Support | Cave POS',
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
      'dl.macos_desc': 'Apple Silicon and Intel universal build.',
      'dl.macos_btn': 'Download for macOS',
      'dl.windows': 'Windows',
      'dl.windows_desc': 'Installer or zipped release package.',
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

      /* footer */
      'footer.rights': 'كهف. جميع الحقوق محفوظة.',

      /* ── Meta titles & descriptions ── */
      'index.meta_title': 'نقطة مبيع كهف — نقطة مبيع مكتبية بدون إنترنت',
      'index.meta_desc':
        'نقطة مبيع كهف المكتبي هو نظام نقطة بيع يعمل بدون إنترنت للمحلات على macOS وWindows وLinux. دفع سريع، بيانات محلية، دعم الباركود، وعرض متعدد العملات.',
      'dl.meta_title': 'التنزيلات | نقطة مبيع كهف',
      'dl.meta_desc':
        'حمّل نقطة مبيع كهف المكتبي لـ macOS أو Windows أو Linux. تطبيق نقطة بيع يعمل بدون إنترنت للمحلات.',
      'sup.meta_title': 'الدعم | نقطة مبيع كهف',
      'sup.meta_desc':
        'احصل على الدعم التقني لنقطة مبيع كهف المكتبي. خطوات استكشاف الأخطاء والإجراءات الشائعة وتعليمات التحديث ومعلومات التواصل.',
      'priv.meta_title': 'سياسة الخصوصية | نقطة مبيع كهف',
      'priv.meta_desc':
        'سياسة الخصوصية لنقطة مبيع كهف المكتبي. تعرّف على كيفية تخزين بيانات عملك محلياً والبيانات التي نعالجها.',
      'terms.meta_title': 'شروط الخدمة | نقطة مبيع كهف',
      'terms.meta_desc':
        'شروط الخدمة لنقطة مبيع كهف المكتبي. افهم حقوقك وترخيصك ومسؤولياتك عند استخدام نقطة مبيع كهف.',

      /* index – hero */
      'index.eyebrow': 'نقاط بيع مكتبية بدون إنترنت',
      'index.beta_tag': 'نسخة تجريبية عامة',
      'index.h1': 'دفع سريع، بيانات محلية موثوقة، عمليات بسيطة.',
      'index.lead':
        'نقطة مبيع كهف المكتبي مصمم للمحلات الحقيقية التي تحتاج إلى السرعة والاستقرار — حتى عند انقطاع الإنترنت.',
      'index.btn_download': 'تحميل النسخة التجريبية',
      'index.btn_support': 'الدعم والوثائق',
      'index.version_loading': 'أحدث إصدار: جارٍ التحميل…',

      /* index – feature card */
      'index.features_title': 'ما ستحصل عليه',
      'index.f1': 'سير عمل نقاط البيع والباركود',
      'index.f2': 'المنتجات والمخزون والفئات',
      'index.f3': 'العملاء والمدفوعات المستحقة',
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
      'dl.macos_desc': 'بناء عالمي لـ Apple Silicon و Intel.',
      'dl.macos_btn': 'تحميل لـ macOS',
      'dl.windows': 'Windows',
      'dl.windows_desc': 'حزمة تثبيت أو ملف مضغوط.',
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
        'نقطة مبيع كهف المكتبي تطبيق يعمل دون الإنترنت أولاً. يتم تخزين بيانات عملك محلياً على جهازك، وأنت من يتحكم في النسخ الاحتياطية والاستعادة.',
      'priv.data_title': 'البيانات التي نعالجها',
      'priv.d1': 'بيانات المنتجات والعملاء والمبيعات التي يدخلها فريقك.',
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
        'يُقدَّم نقطة مبيع كهف المكتبي للعمليات التجارية المشروعة. أنت مسؤول عن بياناتك والامتثال التنظيمي وبيئة النشر.',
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

  /* ─────────────────────────────────────────────────────
     State
  ───────────────────────────────────────────────────── */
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
    fetch('updates/latest.json', { cache: 'no-store' })
      .then((res) => {
        if (!res.ok) throw new Error(`HTTP ${res.status}`);
        return res.json();
      })
      .then((data) => {
        fetchedVersion = typeof data.version === 'string' ? data.version : 'unknown';
        renderVersionLabel();
      })
      .catch(() => {
        fetchedVersion = false;
        renderVersionLabel();
      });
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

    /* lang toggle label: show the OTHER language name */
    const btn = document.getElementById('lang-toggle');
    if (btn) btn.textContent = isRTL ? 'English' : 'العربية';

    localStorage.setItem('cave-pos-lang', lang);
  }

  /* ─────────────────────────────────────────────────────
     Boot
  ───────────────────────────────────────────────────── */
  const saved = localStorage.getItem('cave-pos-lang') || 'en';
  applyLang(saved);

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
