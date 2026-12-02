(() => {
  "use strict";

  const config = window.KINIOO7_SUPABASE || {};
  const SUPABASE_URL = String(config.url || "").replace(/\/$/, "");
  const SUPABASE_KEY = String(config.publishableKey || "");
  const grid = document.querySelector("#grid");
  const search = document.querySelector("#search");
  const status = document.querySelector("#dataStatus");
  const resultCount = document.querySelector("#resultCount");
  const searchBtn = document.querySelector("#searchBtn");
  let products = [];
  let duplicateProductCount = 0;
  let ebayProducts = [];
  let category = "all";
  let language = "en";

  const copy = {
    bn: {
      loading: "পণ্য লোড হচ্ছে…",
      ready: "ডেটাবেস থেকে পণ্য দেখানো হচ্ছে।",
      missingConfig: "Supabase কনফিগারেশন পাওয়া যায়নি। supabase-config.js পরীক্ষা করুন।",
      error: "পণ্য লোড করা যায়নি। Supabase URL, API key, Data API এবং RLS policy পরীক্ষা করুন।",
      empty: "এখনো কোনো পণ্য যোগ করা হয়নি। Admin Dashboard তৈরি হলে সেখান থেকে পণ্য যোগ করতে পারবেন।",
      noResults: "কোনো পণ্য পাওয়া যায়নি। অন্য শব্দ দিয়ে খুঁজুন।",
      details: "Buy Now ↗",
      noLink: "Buy link unavailable",
      results: "টি পণ্য",
      retry: "আবার চেষ্টা করুন",
      ebayLoading: "eBay থেকে পণ্য খোঁজা হচ্ছে…",
      ebayReady: "eBay থেকে পাওয়া পণ্য",
      ebayError: "eBay থেকে পণ্য আনা যায়নি। Function settings ও Logs পরীক্ষা করুন।",
      ebayEmpty: "এই শব্দে eBay-তে কোনো পণ্য পাওয়া যায়নি।"
    },
    en: {
      loading: "Loading products…",
      ready: "Showing products from the database.",
      missingConfig: "Supabase configuration was not found. Check supabase-config.js.",
      error: "Could not load products. Check the Supabase URL, API key, Data API and RLS policy.",
      empty: "No products have been added yet. You will be able to add products from the Admin Dashboard when it is built.",
      noResults: "No products found. Try another search term.",
      details: "Buy Now ↗",
      noLink: "Buy link unavailable",
      results: "products",
      retry: "Try again",
      ebayLoading: "Searching eBay…",
      ebayReady: "Products found on eBay",
      ebayError: "Could not load eBay products. Check Function settings and Logs.",
      ebayEmpty: "No eBay products found for this search."
    }
  };

  function text(key) { return copy[language][key]; }
  function normalize(value) {
    return String(value ?? "").toLocaleLowerCase().replace(/[০-৯]/g, d => "০১২৩৪৫৬৭৮৯".indexOf(d)).trim();
  }
  function safeUrl(value) {
    try {
      const url = new URL(String(value || ""));
      return url.protocol === "https:" || url.protocol === "http:" ? url.href : "";
    } catch (_) { return ""; }
  }

  // Generate a per-click reference shared with Involve Asia via aff_sub.
  function createAffiliateClickRef() {
    const token = window.crypto?.randomUUID
      ? window.crypto.randomUUID()
      : Date.now().toString(36) + "-" + Math.random().toString(36).slice(2, 12);
    return "K7-" + token;
  }

  function withInvolveAsiaSubId(destinationUrl, clickRef) {
    try {
      const url = new URL(destinationUrl);
      if (!/(^|\\.)invl\\.me$/i.test(url.hostname) && !/(^|\\.)involve\\.asia$/i.test(url.hostname)) {
        return destinationUrl;
      }
      url.searchParams.set("aff_sub", clickRef);
      return url.toString();
    } catch (_) {
      return destinationUrl;
    }
  }

  // Record affiliate clicks without delaying or blocking the destination link.
  function trackAffiliateClick({ productId = null, productName = "", platform = "", destinationUrl = "", clickRef = null }) {
    if (!SUPABASE_URL || !SUPABASE_KEY || !destinationUrl) return;

    const payload = {
      product_id: productId == null ? null : String(productId),
      product_name: String(productName || "").slice(0, 500),
      platform: String(platform || "").slice(0, 100),
      destination_url: String(destinationUrl).slice(0, 2000),
      click_ref: clickRef ? String(clickRef).slice(0, 120) : null
    };

    fetch(`${SUPABASE_URL}/rest/v1/affiliate_clicks`, {
      method: "POST",
      headers: {
        apikey: SUPABASE_KEY,
        "Content-Type": "application/json",
        Prefer: "return=minimal"
      },
      body: JSON.stringify(payload),
      keepalive: true
    }).catch(error => {
      console.warn("Kini007 affiliate click tracking failed:", error);
    });
  }
  let categoryTree = [];
  const categoryById = new Map();
  let categoryFilterId = null;
  let regionFilter = "all";

  function indexCategories(rows) {
    categoryById.clear();
    rows.forEach(row => categoryById.set(String(row.id), { ...row, children: [] }));
    const roots = [];
    categoryById.forEach(node => {
      if (node.parent_id != null && categoryById.has(String(node.parent_id))) {
        categoryById.get(String(node.parent_id)).children.push(node);
      } else if (node.parent_id == null) {
        roots.push(node);
      }
    });
    const sortTree = nodes => {
      nodes.sort((a, b) => Number(a.sort_order || 0) - Number(b.sort_order || 0) || String(a.name).localeCompare(String(b.name)));
      nodes.forEach(node => sortTree(node.children));
    };
    sortTree(roots);
    // Break accidental cycles/orphans safely; only reachable nodes appear in navigation.
    categoryTree = roots;
  }

  function categoryDescendantIds(id) {
    const ids = new Set();
    const visit = nodeId => {
      const key = String(nodeId);
      if (ids.has(key)) return;
      ids.add(key);
      const node = categoryById.get(key);
      if (node) node.children.forEach(child => visit(child.id));
    };
    visit(id);
    return ids;
  }

  function closeMegaMenu() {
    const panel = document.querySelector("#megaMenuPanel");
    if (panel) {
      panel.hidden = true;
      panel.removeAttribute("data-root-id");
    }
    document.querySelectorAll(".mega-root-group").forEach(node => {
      node.classList.remove("is-open");
      node.querySelector(".mega-root-toggle")?.setAttribute("aria-expanded", "false");
    });
  }

  function chooseCategory(id, label) {
    categoryFilterId = id == null ? null : String(id);
    const activeLabel = document.querySelector("#activeCategoryLabel");
    if (activeLabel) activeLabel.textContent = label || "All categories";
    closeMegaMenu();
    render();
    document.querySelector("#discover")?.scrollIntoView({ behavior: "smooth", block: "start" });
  }

  function appendCategoryBranch(node, container, depth) {
    const branch = make("div", "mega-menu-branch");
    branch.dataset.depth = String(depth);
    const button = make("button", depth === 0 ? "mega-child-title" : "mega-nested-category", node.name);
    button.type = "button";
    button.addEventListener("click", () => chooseCategory(node.id, node.name));
    branch.appendChild(button);
    if (node.children.length) {
      const children = make("div", "mega-menu-nested");
      node.children.forEach(child => appendCategoryBranch(child, children, depth + 1));
      branch.appendChild(children);
    }
    container.appendChild(branch);
  }

  function openRootMenu(root, group, panel) {
    const isAlreadyOpen = !panel.hidden && panel.dataset.rootId === String(root.id);
    closeMegaMenu();
    if (isAlreadyOpen) return;

    group.classList.add("is-open");
    const toggle = group.querySelector(".mega-root-toggle");
    toggle?.setAttribute("aria-expanded", "true");
    panel.dataset.rootId = String(root.id);
    panel.replaceChildren();

    const heading = make("div", "mega-menu-heading");
    const title = make("strong", "", root.name);
    const viewAll = make("button", "mega-view-all", "View all " + root.name);
    viewAll.type = "button";
    viewAll.addEventListener("click", () => chooseCategory(root.id, root.name));
    heading.append(title, viewAll);
    panel.appendChild(heading);

    if (!root.children.length) {
      panel.appendChild(make("p", "mega-menu-empty", "No subcategories available."));
    } else {
      root.children.forEach(child => {
        const column = make("div", "mega-menu-column");
        appendCategoryBranch(child, column, 0);
        panel.appendChild(column);
      });
    }
    panel.hidden = false;
  }

  function buildMegaMenu() {
    const host = document.querySelector("#megaCategoryItems");
    const panel = document.querySelector("#megaMenuPanel");
    if (!host || !panel) return;
    host.replaceChildren();
    if (!categoryTree.length) {
      host.appendChild(make("span", "mega-loading", "No categories available. Run the SQL migration."));
      return;
    }

    categoryTree.forEach(root => {
      const group = make("div", "mega-root-group");
      const select = make("button", "mega-root-select", root.name);
      select.type = "button";
      select.setAttribute("aria-label", "Show products in " + root.name);
      select.addEventListener("click", () => chooseCategory(root.id, root.name));
      group.appendChild(select);
      // Flat categories have no submenu; only show an arrow when children exist.
      if (root.children.length) {
        select.setAttribute("aria-haspopup", "true");
        select.setAttribute("aria-expanded", "false");
        const toggle = make("button", "mega-root-toggle", "▾");
        toggle.type = "button";
        toggle.setAttribute("aria-label", "Open " + root.name + " submenu");
        toggle.setAttribute("aria-haspopup", "true");
        toggle.setAttribute("aria-expanded", "false");
        toggle.addEventListener("click", () => openRootMenu(root, group, panel));
        group.appendChild(toggle);
      }
      host.appendChild(group);
    });
  }

  async function loadCategories() {
    if (!SUPABASE_URL || !SUPABASE_KEY) return;
    const response = await fetch(
      SUPABASE_URL + "/rest/v1/product_categories?select=id,name,slug,parent_id,description,image_url,sort_order,is_active&is_active=eq.true&order=sort_order.asc,name.asc&limit=2000",
      { headers: { apikey: SUPABASE_KEY, Accept: "application/json" }, cache: "no-store" }
    );
    if (!response.ok) throw new Error("Category API returned " + response.status);
    const rows = await response.json();
    indexCategories(Array.isArray(rows) ? rows : []);
    buildMegaMenu();
  }

  function categoryMatches(product, selected) {
    if (selected === "all") return true;
    if (selected === "bd") return /bangladesh|\bbd\b/i.test(String(product.region || ""));
    if (selected === "global") return /global|international/i.test(String(product.region || ""));
    return false;
  }

  function classifyHeadphoneProduct(product, searchable) {
    const name = normalize(product.name);
    const metadata = normalize([
      product.category, product.subcategory, product.brand,
      product.platform,
      ...(Array.isArray(product.tags) ? product.tags : [])
    ].join(" "));
    const textValue = name + " " + metadata + " " + normalize(product.description);
    if (/\b(case|cover|replacement|spare|ear ?tips?|silicone tips?|headphone stand|earphone pouch)\b/i.test(textValue)) return null;

    const wirelessEarbuds = /\b(earbuds?|tws|true wireless|airpods|galaxy buds|redmi buds|pixel buds|freebuds|wireless in[- ]?ear|wireless earphones?)\b/i.test(textValue);
    if (wirelessEarbuds) return "wireless-earbuds";

    const wired = /\b(wired|3\.5\s?mm|aux(?:iliary)?|corded)\b/i.test(name + " " + metadata) ||
      /\b(wired (?:headphones?|earphones?|headsets?)|in[- ]?ear wired)\b/i.test(textValue);
    if (wired) return "wired-headphones";

    const overEar = /\b(over[- ]?ear|on[- ]?ear|beats solo|sony wh[- ]?\d|bose quietcomfort|sennheiser hd|jbl tune)\b/i.test(textValue);
    if (overEar) return "over-ear-headphones";

    // Generic headphone/headset listings are included in the parent category,
    // but not guessed into a specific child unless their metadata is explicit.
    return null;
  }

  function matchesWirelessEarbuds(product, searchable) {
    return classifyHeadphoneProduct(product, searchable) === "wireless-earbuds";
  }

  function legacyRootSlug(product) {
    const slugify = value => normalize(value).replace(/[^a-z0-9]+/g, "-").replace(/^-|-$/g, "");
    const aliases = {
      electronics: ["electronics", "electronic", "tech", "technology", "mobile", "mobiles", "smartphones", "smartphone"],
      fashion: ["fashion", "clothing", "apparel"],
      "home-living": ["home", "home-living"],
      "beauty-personal-care": ["beauty", "personal-care"],
      "health-wellness": ["health", "fitness", "wellness"],
      "sports-outdoors": ["sports", "sport", "outdoors"],
      "books-education": ["books", "book", "study", "education"],
      automotive: ["automotive", "automobile", "car", "cars", "motorcycle"],
      "jewelry-watches": ["jewelry", "jewellery", "diamond", "watches", "watch"],
      gaming: ["gaming", "games"]
    };
    for (const value of [product.category, product.subcategory]) {
      const slug = slugify(value);
      if (!slug) continue;
      const match = Object.entries(aliases).find(([, values]) =>
        values.some(alias => slug === slugify(alias) || slug.split("-").includes(alias))
      );
      if (match) return match[0];
    }
    return null;
  }

  function legacyCategoryMatch(product, selectedId) {
    const node = categoryById.get(String(selectedId));
    if (!node) return false;

    let root = node, guard = 0;
    while (root.parent_id && guard++ < 4) {
      const parent = categoryById.get(String(root.parent_id));
      if (!parent) break;
      root = parent;
    }

    const slugify = value => normalize(value).replace(/[^a-z0-9]+/g, "-").replace(/^-|-$/g, "");
    const category = slugify(product.category);
    const subcategory = slugify(product.subcategory);
    const title = normalize(product.name);
    const metadata = normalize([
      product.description, product.brand, product.platform,
      ...(Array.isArray(product.tags) ? product.tags : [])
    ].join(" "));
    const allText = [title, metadata, category, subcategory].join(" ");

    // Explicit legacy category metadata takes precedence over stale category_id.
    const rootAliases = {
      electronics: ["electronics", "electronic", "tech", "technology", "mobile", "mobiles", "smartphones", "smartphone"],
      fashion: ["fashion", "clothing", "apparel"],
      "home-living": ["home", "home-living", "home-living"],
      "beauty-personal-care": ["beauty", "personal-care"],
      "health-wellness": ["health", "fitness", "wellness"],
      "sports-outdoors": ["sports", "sport", "outdoors"],
      "books-education": ["books", "book", "study", "education"],
      automotive: ["automotive", "automobile", "car", "cars", "motorcycle"],
      "jewelry-watches": ["jewelry", "jewellery", "diamond", "watches", "watch"],
      gaming: ["gaming", "games"]
    };
    const knownRoots = Object.entries(rootAliases);
    const explicitRoot = [category, subcategory].map(value => {
      const tokens = value.split("-").filter(Boolean);
      return knownRoots.find(([, aliases]) =>
        aliases.some(alias => value === slugify(alias) || tokens.includes(alias))
      )?.[0] || null;
    }).find(Boolean);
    if (explicitRoot && explicitRoot !== root.slug) return false;

    if (String(product.category_id) === String(node.id)) return true;
    if (subcategory === node.slug || subcategory === slugify(node.name)) return true;

    const childKeywords = {
      "android-phones": ["android", "samsung", "galaxy", "pixel", "redmi", "xiaomi", "oneplus", "vivo", "oppo", "realme", "blackview", "unihertz", "infinix", "tecno", "motorola", "huawei", "honor", "poco", "iqoo", "nubia", "nothing phone"],
      iphone: ["iphone", "apple iphone"],
      "feature-phones": ["feature phone", "keypad phone", "basic phone", "dumb phone"],
      tablets: ["tablet", "ipad", "galaxy tab", "redmi pad"],
      laptops: ["laptop", "notebook", "macbook"],
      "gaming-laptops": ["gaming laptop", "rog", "legion", "predator", "omen"],
      "wireless-earbuds": ["earbud", "tws", "true wireless", "airpods", "galaxy buds", "redmi buds", "pixel buds", "freebuds", "wireless earphone"],
      "over-ear-headphones": ["over-ear", "over ear", "on-ear", "on ear", "beats solo", "sony wh", "bose quietcomfort", "sennheiser hd", "jbl tune"],
      "wired-headphones": ["wired headphone", "wired earphone", "3.5mm", "3.5 mm", "aux headphone", "corded earphone"],
      "shoes-footwear": ["shoe", "boot", "sneaker", "slipper", "sandal"],
      sneakers: ["sneaker", "trainers"],
      boots: ["boot"],
      sandals: ["sandal", "flip flop"],
      "men-clothing": ["men clothing", "mens clothing", "men's clothing"],
      "women-clothing": ["women clothing", "womens clothing", "women's clothing", "dress", "blouse"],
      skincare: ["skincare", "skin care", "serum", "cleanser", "moisturizer", "sunscreen"],
      "kitchen-dining": ["kitchen", "cookware", "pan", "utensil", "tableware"],
      "gym-equipment": ["gym", "dumbbell", "weight", "fitness equipment"]
    };
    const containsTerm = (textValue, term) => {
      const escaped = normalize(term).replace(/[.*+?^${}()|[\]\\]/g, "\\$&").replace(/\s+/g, "\\s+");
      return new RegExp("(^|[^a-z0-9])" + escaped + "($|[^a-z0-9])", "i").test(textValue);
    };
    const terms = childKeywords[node.slug] || [node.slug.replace(/-/g, " "), node.name.toLowerCase()];
    const isAccessory = /\b(case|cover|screen protector|replacement|spare|ear ?tips?|silicone tips?|phone holder|phone mount)\b/i.test(allText);

    if (node.id !== root.id) {
      if (isAccessory && ["android-phones", "iphone", "wireless-earbuds", "over-ear-headphones", "wired-headphones"].includes(node.slug)) return false;
      return terms.some(term => containsTerm(allText, term));
    }

    // Root-category matching uses exact legacy category labels or product-type terms.
    const exactAliases = rootAliases[root.slug] || [root.slug];
    if (exactAliases.some(alias => category === slugify(alias) || subcategory === slugify(alias))) return true;

    const rootKeywords = {
      electronics: ["smartphone", "mobile phone", "android phone", "iphone", "tablet", "ipad", "laptop", "notebook", "computer", "monitor", "keyboard", "mouse", "camera", "television", "smart tv", "headphone", "earphone", "earbud", "speaker", "router", "wifi", "smartwatch", "charger", "power bank", "projector", "car stereo"],
      fashion: ["clothing", "apparel", "dress", "shirt", "trouser", "jeans", "jacket", "cardigan", "shoe", "sneaker", "slipper", "sandal", "handbag", "wallet"],
      "home-living": ["furniture", "kitchenware", "cookware", "bedding", "lamp", "lighting", "home decor"],
      "beauty-personal-care": ["skincare", "makeup", "cosmetic", "moisturizer", "sunscreen", "shampoo", "perfume"],
      "health-wellness": ["medical device", "fitness tracker", "massage gun", "blood pressure monitor"],
      "sports-outdoors": ["sportswear", "camping", "hiking", "cycling", "gym equipment"],
      "books-education": ["textbook", "novel", "workbook", "stationery", "educational book"],
      automotive: ["car accessory", "motorcycle accessory", "car stereo", "dash cam"],
      "jewelry-watches": ["jewelry", "jewellery", "wristwatch", "watch strap", "diamond"],
      gaming: ["gaming console", "game controller", "gaming keyboard", "gaming mouse"]
    };
    return (rootKeywords[root.slug] || []).some(term => containsTerm(allText, term));
  }

  // Hide only exact duplicate listings in the homepage view. This does not
  // delete or modify Supabase records, and separate marketplace listings remain.
  function deduplicateProducts(rows) {
    const seen = new Set();
    const unique = [];
    let duplicates = 0;

    rows.forEach(product => {
      const url = safeUrl(product.product_url);
      if (!url) {
        unique.push(product);
        return;
      }

      let listingKey = url;
      try {
        const parsed = new URL(url);
        for (const key of [...parsed.searchParams.keys()]) {
          if (/^(utm_.+|ref|tag|campid|customid|mkcid|mkevt|toolid|mkrid|siteid)$/i.test(key)) {
            parsed.searchParams.delete(key);
          }
        }
        parsed.searchParams.sort();
        listingKey = parsed.origin + parsed.pathname + (parsed.search ? parsed.search : "");
      } catch (_) {}

      const key = normalize(product.platform || "unknown") + "|" + listingKey;
      if (seen.has(key)) {
        duplicates += 1;
        return;
      }
      seen.add(key);
      unique.push(product);
    });

    return { products: unique, duplicates };
  }

  function formatPrice(price, currency) {
    if (price === null || price === undefined || price === "") return "";
    const amount = Number(price);
    if (!Number.isFinite(amount)) return `${price} ${currency || ""}`.trim();
    const code = String(currency || "BDT").toUpperCase();
    try {
      return new Intl.NumberFormat("en-US", {
        style: "currency", currency: code, maximumFractionDigits: 2
      }).format(amount);
    } catch (_) {
      return `${amount.toLocaleString("en-US")} ${code}`;
    }
  }
  function make(tag, className, value) {
    const node = document.createElement(tag);
    if (className) node.className = className;
    if (value !== undefined && value !== null) node.textContent = String(value);
    return node;
  }
  function render() {
    const query = normalize(search.value);
    const descendantIds = categoryFilterId ? categoryDescendantIds(categoryFilterId) : null;
    const visible = products.filter(product => {
      const searchable = normalize([
        product.name, product.description, product.category, product.subcategory,
        product.brand, product.platform, product.region,
        ...(Array.isArray(product.tags) ? product.tags : [])
      ].join(" "));
      const selectedCategory = categoryFilterId ? categoryById.get(String(categoryFilterId)) : null;
      const audioSubcategories = ["wireless-earbuds", "over-ear-headphones", "wired-headphones"];
      const detectedAudioType = audioSubcategories.includes(selectedCategory?.slug)
        ? classifyHeadphoneProduct(product, searchable)
        : null;
      const isAudioChild = audioSubcategories.includes(selectedCategory?.slug);
      const categoryIdExists = product.category_id != null &&
        categoryById.has(String(product.category_id));
      const categoryIdMatch = categoryFilterId && descendantIds.has(String(product.category_id));
      const legacyMatch = categoryFilterId ? legacyCategoryMatch(product, categoryFilterId) : false;
      let selectedRoot = selectedCategory;
      let rootGuard = 0;
      while (selectedRoot?.parent_id != null && rootGuard++ < 8) {
        const parent = categoryById.get(String(selectedRoot.parent_id));
        if (!parent) break;
        selectedRoot = parent;
      }
      const explicitLegacyRoot = legacyRootSlug(product);
      const legacyRootConflict = Boolean(explicitLegacyRoot && selectedRoot && explicitLegacyRoot !== selectedRoot.slug);
      // When a product has explicit legacy category metadata, use that metadata
      // as the source of truth even if category_id points to an existing but stale
      // category row. Previously we only handled the conflicting-root case, which
      // still hid correctly labelled TECH/FASHION products when the stale ID did
      // not belong to the selected category.
      // Flat Main Categories use the canonical category_id written by the
      // migration. Do not compare their new slugs against legacy root labels
      // (for example, "mobile-phones" versus the old "electronics" value).
      // This prevents correctly mapped products from disappearing in the UI.
      const isFlatMainCategory = Boolean(selectedCategory && selectedCategory.parent_id == null);
      const categoryMatch = !categoryFilterId
        ? true
        : isFlatMainCategory
          ? Boolean(categoryIdMatch)
          : explicitLegacyRoot
            ? (explicitLegacyRoot !== selectedRoot?.slug
                ? false
                : isAudioChild && detectedAudioType
                  ? detectedAudioType === selectedCategory.slug
                  : legacyMatch)
            : isAudioChild
              ? (detectedAudioType
                  ? detectedAudioType === selectedCategory.slug
                  : Boolean(categoryIdMatch) || (!categoryIdExists && legacyMatch))
              : Boolean(categoryIdMatch) || (!categoryIdExists && legacyMatch);
      const regionMatch = regionFilter === "all" || normalize(product.region).includes(normalize(regionFilter));
      return categoryMatch && regionMatch && (!query || searchable.includes(query));
    });

    grid.replaceChildren();
    if (resultCount) {
      const duplicateNote = duplicateProductCount
        ? " · " + duplicateProductCount + " repeated listings hidden"
        : "";
      resultCount.textContent = visible.length + " " + text("results") + duplicateNote;
    }

    if (!visible.length) {
      const empty = make("div", "empty", products.length ? text("noResults") : text("empty"));
      grid.appendChild(empty);
      return;
    }

    const fragment = document.createDocumentFragment();
    visible.forEach(product => {
      const card = make("article", "card");
      card.dataset.productId = String(product.id);
      const imageUrl = safeUrl(product.image_url);
      if (imageUrl) {
        const imageWrap = make("div", "art image-art");
        const image = make("img", "product-image");
        image.src = imageUrl;
        image.alt = product.name || "Product image";
        image.loading = "lazy";
        image.referrerPolicy = "no-referrer";
        image.addEventListener("error", () => {
          imageWrap.replaceChildren(make("span", "image-fallback", "🛍️"));
        }, { once: true });
        imageWrap.appendChild(image);
        card.appendChild(imageWrap);
      } else {
        card.appendChild(make("div", "art", "🛍️"));
      }

      if (Array.isArray(product.gallery_urls) && product.gallery_urls.length) {
        const gallery = make("div", "k7-product-gallery");
        product.gallery_urls.slice(0, 4).forEach(url => {
          const safe = safeUrl(url);
          if (!safe) return;
          const thumb = make("img", "k7-gallery-thumb");
          thumb.src = safe; thumb.alt = product.name || "Product gallery"; thumb.loading = "lazy";
          gallery.appendChild(thumb);
        });
        if (gallery.childElementCount) card.appendChild(gallery);
      }
      if (product.video_url) {
        const videoUrl = safeUrl(product.video_url);
        if (videoUrl) {
          const videoWrap = make("div", "k7-product-video");
          let embed = "";
          try {
            const parsed = new URL(videoUrl);
            const videoId = parsed.hostname.includes("youtu.be") ? parsed.pathname.slice(1) : parsed.searchParams.get("v");
            if (videoId) embed = "https://www.youtube-nocookie.com/embed/" + encodeURIComponent(videoId);
          } catch (_) {}
          if (embed) {
            const frame = document.createElement("iframe");
            frame.src = embed; frame.title = product.name + " video"; frame.loading = "lazy";
            frame.allow = "accelerometer; autoplay; clipboard-write; encrypted-media; gyroscope; picture-in-picture; web-share";
            frame.allowFullscreen = true; videoWrap.appendChild(frame);
          } else {
            const player = document.createElement("video");
            player.controls = true; player.playsInline = true; player.preload = "metadata";
            const source = document.createElement("source"); source.src = videoUrl;
            player.appendChild(source); videoWrap.appendChild(player);
          }
          card.appendChild(videoWrap);
        }
      }
      const body = make("div", "card-body");
      const assignedCategory = product.category_id != null ? categoryById.get(String(product.category_id)) : null;
      const label = [product.platform, assignedCategory?.name || product.subcategory || product.category].filter(Boolean).join(" • ") || product.region || "Kini007";
      body.appendChild(make("span", "badge", label));
      body.appendChild(make("h3", "", product.name || "Unnamed product"));
      if (product.description) body.appendChild(make("p", "", product.description));
      const price = formatPrice(product.price, product.currency);
      if (price) body.appendChild(make("div", "product-price", price));
      const link = safeUrl(product.product_url);
      const action = make(link ? "a" : "span", link ? "product-link" : "product-link disabled", link ? text("details") : text("noLink"));
      if (link) {
        action.href = link;
        action.target = "_blank";
        action.rel = "noopener noreferrer sponsored";
        action.addEventListener("click", event => {
          const clickRef = createAffiliateClickRef();
          const trackedLink = withInvolveAsiaSubId(link, clickRef);
          trackAffiliateClick({
            productId: product.id,
            productName: product.name,
            platform: product.platform,
            destinationUrl: trackedLink,
            clickRef
          });

          // For Involve Asia short links, navigate to the per-click URL carrying aff_sub.
          if (trackedLink !== link) {
            event.preventDefault();
            window.open(trackedLink, "_blank", "noopener,noreferrer");
          }
        });
      }
      body.appendChild(action);
      card.appendChild(body);
      fragment.appendChild(card);
    });
    grid.appendChild(fragment);
  }

  function renderEbayProducts() {
    const ebayGrid = document.querySelector("#ebayGrid");
    if (!ebayGrid) return;
    ebayGrid.replaceChildren();
    if (!ebayProducts.length) {
      ebayGrid.appendChild(make("div", "empty", text("ebayEmpty")));
      return;
    }
    const fragment = document.createDocumentFragment();
    ebayProducts.forEach(item => {
      const card = make("article", "card");
      const imageUrl = safeUrl(item.image?.imageUrl || item.thumbnailImages?.[0]?.imageUrl);
      if (imageUrl) {
        const imageWrap = make("div", "art image-art");
        const image = make("img", "product-image");
        image.src = imageUrl;
        image.alt = item.title || "eBay product";
        image.loading = "lazy";
        image.referrerPolicy = "no-referrer";
        image.addEventListener("error", () => imageWrap.replaceChildren(make("span", "image-fallback", "🛍️")), { once: true });
        imageWrap.appendChild(image);
        card.appendChild(imageWrap);
      } else {
        card.appendChild(make("div", "art", "🛍️"));
      }
      const body = make("div", "card-body");
      const categoryName = item.categories?.[0]?.categoryName || "Global";
      body.appendChild(make("span", "badge", `eBay Global • ${categoryName}`));
      body.appendChild(make("h3", "", item.title || "eBay product"));
      const details = [item.condition, item.shortDescription].filter(Boolean).join(" • ");
      if (details) body.appendChild(make("p", "", details));
      const priceValue = item.price?.value;
      const currency = item.price?.currency || "USD";
      const price = formatPrice(priceValue, currency);
      if (price) body.appendChild(make("div", "product-price", price));
      const link = safeUrl(item.itemWebUrl);
      const action = make(link ? "a" : "span", link ? "product-link" : "product-link disabled", link ? text("details") : text("noLink"));
      if (link) {
        action.href = link;
        action.target = "_blank";
        action.rel = "noopener noreferrer sponsored";
        action.addEventListener("click", () => {
          trackAffiliateClick({
            productId: item.itemId || item.legacyItemId || null,
            productName: item.title || "eBay product",
            platform: "eBay",
            destinationUrl: link
          });
        });
      }
      body.appendChild(action);
      card.appendChild(body);
      fragment.appendChild(card);
    });
    ebayGrid.appendChild(fragment);
  }

  async function searchEbay() {
    const query = String(search.value || "").trim();
    const section = document.querySelector("#ebaySection");
    const ebayStatus = document.querySelector("#ebayStatus");
    if (!section || !ebayStatus) return;
    if (!query) {
      section.hidden = true;
      ebayProducts = [];
      return;
    }
    section.hidden = false;
    ebayStatus.textContent = text("ebayLoading");
    document.querySelector("#ebayGrid").replaceChildren(make("div", "empty", text("ebayLoading")));
    try {
      const response = await fetch(`${SUPABASE_URL}/functions/v1/dynamic-worker`, {
        method: "POST",
        headers: {
          apikey: SUPABASE_KEY,
          "Content-Type": "application/json"
        },
        body: JSON.stringify({ query }),
        cache: "no-store"
      });
      const payload = await response.json().catch(() => ({}));
      if (!response.ok || payload.success === false) {
        throw new Error(payload.error || `Function returned ${response.status}`);
      }
      ebayProducts = Array.isArray(payload.products) ? payload.products : [];
      ebayStatus.textContent = `${text("ebayReady")} (${payload.total ?? ebayProducts.length})`;
      renderEbayProducts();
    } catch (error) {
      console.error("Kini007 eBay search error:", error);
      ebayProducts = [];
      ebayStatus.textContent = `${text("ebayError")} ${error.message || ""}`;
      document.querySelector("#ebayGrid").replaceChildren(make("div", "empty", text("ebayError")));
    }
  }

  async function loadProducts() {
    if (!SUPABASE_URL || !SUPABASE_KEY) {
      status.textContent = text("missingConfig");
      grid.replaceChildren(make("div", "empty", text("missingConfig")));
      return;
    }
    status.textContent = text("loading");
    grid.replaceChildren(make("div", "empty", text("loading")));

    const baseColumns = "id,name,description,category,brand,price,currency,image_url,product_url,platform,region,is_active,created_at";
    const categoryColumns = baseColumns + ",category_id";
    const extendedColumns = categoryColumns + ",video_url,gallery_urls,specifications,tags,is_featured,subcategory,sku";
    const makeEndpoint = columns =>
      `${SUPABASE_URL}/rest/v1/products?select=${columns}&is_active=eq.true&order=created_at.desc&limit=1000`;

    async function requestProducts(columns) {
      const controller = new AbortController();
      const timeout = setTimeout(() => controller.abort(), 15000);
      try {
        return await fetch(makeEndpoint(columns), {
          method: "GET",
          headers: {
            // Supabase publishable keys belong in apikey, not Authorization.
            apikey: SUPABASE_KEY,
            Accept: "application/json"
          },
          cache: "no-store",
          signal: controller.signal
        });
      } finally {
        clearTimeout(timeout);
      }
    }

    try {
      let response = await requestProducts(extendedColumns);

      // Optional catalog fields are added by a separate migration. If that
      // migration has not been applied (or PostgREST has a stale schema cache),
      // fall back to the original product columns so the homepage still works.
      if (response.status === 400 || response.status === 404 || response.status === 406) {
        const detail = await response.clone().text().catch(() => "");
        if (/column|schema cache|does not exist|could not find/i.test(detail)) {
          console.warn("Kini007 optional product columns unavailable; using core fields:", detail);
          response = await requestProducts(categoryColumns);
          if (response.status === 400 || response.status === 404 || response.status === 406) {
            const categoryDetail = await response.clone().text().catch(() => "");
            if (/category_id|column|schema cache|does not exist|could not find/i.test(categoryDetail)) {
              response = await requestProducts(baseColumns);
            }
          }
        }
      }

      if (!response.ok) {
        const detail = await response.text().catch(() => "");
        throw new Error(`Supabase returned ${response.status}: ${detail.slice(0, 240)}`);
      }

      const data = await response.json();
      const deduplicated = deduplicateProducts(Array.isArray(data) ? data : []);
      products = deduplicated.products;
      duplicateProductCount = deduplicated.duplicates;
      status.textContent = text("ready");
      render();
    } catch (error) {
      console.error("Kini007 product loading error:", error);
      const message = error.name === "AbortError"
        ? "Product request timed out after 15 seconds. Please retry."
        : `${text("error")} ${error.message || ""}`;
      status.textContent = message;
      grid.replaceChildren(make("div", "empty", message));
      const retry = make("button", "retry-button", text("retry"));
      retry.type = "button";
      retry.addEventListener("click", loadProducts);
      grid.appendChild(retry);
    }
  }

  document.querySelector("[data-category-all]")?.addEventListener("click", () => chooseCategory(null, "All categories"));
  document.addEventListener("click", event => {
    const nav = document.querySelector("#categoryNavigation");
    if (nav && !nav.contains(event.target)) closeMegaMenu();
  });
  document.addEventListener("keydown", event => {
    if (event.key === "Escape") closeMegaMenu();
  });
  document.querySelectorAll("[data-region]").forEach(button => {
    button.addEventListener("click", () => {
      regionFilter = button.dataset.region || "all";
      document.querySelectorAll("[data-region]").forEach(node => node.classList.toggle("active", node === button));
      render();
    });
  });
  let searchDebounce;
  search.addEventListener("input", () => {
    clearTimeout(searchDebounce);
    searchDebounce = setTimeout(render, 120);
  });
  function handleSearch() { render(); searchEbay(); }
  searchBtn.addEventListener("click", handleSearch);
  search.addEventListener("keydown", event => { if (event.key === "Enter") handleSearch(); });

  document.querySelector("#year").textContent = new Date().getFullYear();
  let installPrompt;
  window.addEventListener("beforeinstallprompt", event => {
    event.preventDefault();
    installPrompt = event;
    document.querySelector("#installBtn").hidden = false;
  });
  document.querySelector("#installBtn").addEventListener("click", async () => {
    if (!installPrompt) return;
    installPrompt.prompt();
    await installPrompt.userChoice;
    installPrompt = null;
    document.querySelector("#installBtn").hidden = true;
  });
  if ("serviceWorker" in navigator) {
    window.addEventListener("load", () => navigator.serviceWorker.register("./sw.js").catch(console.error));
  }

  loadCategories().catch(error => console.warn("KINI007 category load:", error)).finally(loadProducts);
})();
