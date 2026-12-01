(() => {
  "use strict";

  const cfg = window.KINIOO7_SUPABASE || {};
  const supabaseLib = window.supabase;
  const $ = (id) => document.getElementById(id);
  let analyticsClient = null;
  let activeRows = [];
  let commissionRows = [];
  let commissionPreview = [];

  function addStyles() {
    if ($("affiliateAnalyticsStyles")) return;
    const style = document.createElement("style");
    style.id = "affiliateAnalyticsStyles";
    style.textContent = `
      .affiliate-grid{display:grid;grid-template-columns:repeat(auto-fit,minmax(170px,1fr));gap:14px;margin:18px 0}
      .affiliate-card{background:var(--panel,#fff);border:1px solid var(--border,#e2e8f0);border-radius:14px;padding:18px}
      .affiliate-card span{display:block;color:var(--muted,#64748b);font-size:13px}
      .affiliate-card strong{display:block;font-size:28px;margin-top:8px;color:var(--text,#102a43)}
      .affiliate-panel{background:var(--panel,#fff);border:1px solid var(--border,#e2e8f0);border-radius:14px;padding:18px;margin-top:16px}
      .affiliate-panel h3{margin:0 0 12px}
      .affiliate-table-wrap{overflow:auto}
      .affiliate-table{width:100%;border-collapse:collapse;min-width:560px}
      .affiliate-table th,.affiliate-table td{padding:11px 10px;text-align:left;border-bottom:1px solid var(--border,#e2e8f0);font-size:13px}
      .affiliate-table th{color:var(--muted,#64748b);font-weight:600}
      .affiliate-muted{color:var(--muted,#64748b);font-size:13px}
      .affiliate-toolbar{display:flex;justify-content:space-between;align-items:center;gap:12px;flex-wrap:wrap}
      .affiliate-toolbar button,.affiliate-toolbar select{border:1px solid var(--border,#d9e2ec);border-radius:8px;padding:9px 13px;cursor:pointer;background:var(--panel,#fff);color:var(--text,#102a43);font:inherit}
      .affiliate-toolbar button{background:#102a43;color:white;border-color:#102a43}
      .affiliate-toolbar button:disabled{opacity:.55;cursor:wait}\n      .commission-status-control{display:inline-flex;gap:6px;align-items:center;min-width:190px;vertical-align:middle}\n      .commission-status-control select{max-width:120px;padding:7px;border:1px solid var(--border,#d9e2ec);border-radius:7px;background:var(--panel,#fff);color:var(--text,#102a43)}\n      .commission-status-control button{padding:7px 10px;border:0;border-radius:7px;background:#102a43;color:#fff;cursor:pointer}\n      .commission-status-control button:disabled{opacity:.55;cursor:wait}\n      .commission-delete-button{display:inline-block;vertical-align:middle;margin:0 0 0 8px;padding:7px 10px;border:1px solid #b42318;border-radius:7px;background:#fff;color:#b42318;cursor:pointer;font:inherit}\n      .commission-delete-button:disabled{opacity:.55;cursor:wait}
      .affiliate-chart{width:100%;height:260px;display:block;overflow:visible}
      .affiliate-chart text{font:12px sans-serif;fill:var(--muted,#64748b)}
      .affiliate-chart .gridline{stroke:var(--border,#e2e8f0);stroke-width:1}
      .affiliate-chart .trendline{fill:none;stroke:#159b91;stroke-width:3;stroke-linecap:round;stroke-linejoin:round}
      .affiliate-chart .trendpoint{fill:#159b91}
      @media(max-width:600px){.affiliate-toolbar{align-items:stretch}.affiliate-toolbar select,.affiliate-toolbar button{width:100%}}
    `;
    document.head.append(style);
  }

  function buildView() {
    if ($("view-affiliate")) return;
    const storeView = $("view-stores");
    if (!storeView) return;

    const nav = document.createElement("button");
    nav.className = "nav-item";
    nav.dataset.view = "affiliate";
    nav.innerHTML = '<span aria-hidden="true">↗</span> <span>Affiliate Analytics</span>';
    const storesNav = document.querySelector('.nav-item[data-view="stores"]');
    if (storesNav) storesNav.insertAdjacentElement("afterend", nav);

    const view = document.createElement("section");
    view.className = "view";
    view.id = "view-affiliate";
    view.hidden = true;
    view.innerHTML = `
      <div class="section-toolbar">
        <div><h2>Affiliate Click Analytics</h2><p>কোন পণ্যে এবং কোন marketplace-এ কতবার ক্লিক হয়েছে দেখুন।</p></div>
        <div class="affiliate-toolbar">
          <select id="affiliateDateRange" aria-label="Date range">
            <option value="today">আজ</option>
            <option value="7" selected>শেষ ৭ দিন</option>
            <option value="30">শেষ ৩০ দিন</option>
            <option value="all">সব সময়</option>
          </select>
          <button type="button" id="affiliateRefresh">Refresh</button>
          <button type="button" id="affiliateExport">Export CSV</button>
        </div>
      </div>
      <p class="affiliate-muted" id="affiliateUpdated">ডেটা লোড হয়নি</p>
      <div class="affiliate-grid">
        <article class="affiliate-card"><span>মোট Affiliate Clicks</span><strong id="affiliateTotal">—</strong></article>
        <article class="affiliate-card"><span>এই সময়ের রেকর্ড</span><strong id="affiliateLoaded">—</strong></article>
        <article class="affiliate-card"><span>ভিন্ন Platform</span><strong id="affiliatePlatforms">—</strong></article>
        <article class="affiliate-card"><span>ভিন্ন Product</span><strong id="affiliateProducts">—</strong></article>
      </div>
      <div class="affiliate-panel"><h3>Click Trend</h3><p class="affiliate-muted">নির্বাচিত সময় অনুযায়ী প্রতিদিনের ক্লিক</p><svg id="affiliateTrendChart" class="affiliate-chart" viewBox="0 0 900 260" role="img" aria-label="Daily affiliate click trend"></svg></div>
      <div class="affiliate-panel"><h3>Platform অনুযায়ী ক্লিক</h3><div class="affiliate-table-wrap"><table class="affiliate-table"><thead><tr><th>Platform</th><th>Clicks</th></tr></thead><tbody id="affiliatePlatformRows"><tr><td colspan="2">লোড হচ্ছে…</td></tr></tbody></table></div></div>
      <div class="affiliate-panel"><h3>সবচেয়ে বেশি ক্লিক পাওয়া পণ্য</h3><div class="affiliate-table-wrap"><table class="affiliate-table"><thead><tr><th>Product</th><th>Platform</th><th>Clicks</th></tr></thead><tbody id="affiliateTopRows"><tr><td colspan="3">লোড হচ্ছে…</td></tr></tbody></table></div></div>
      <div class="affiliate-panel"><h3>সাম্প্রতিক Affiliate Clicks</h3><p class="affiliate-muted" id="affiliateRecentCaption">রেকর্ড লোড হচ্ছে…</p><div class="affiliate-table-wrap"><table class="affiliate-table"><thead><tr><th>সময়</th><th>Product</th><th>Platform</th><th>Destination</th></tr></thead><tbody id="affiliateRecentRows"><tr><td colspan="4">লোড হচ্ছে…</td></tr></tbody></table></div></div>
      <div class="affiliate-panel">
        <div class="affiliate-toolbar"><div><h3>Affiliate Commission Tracking</h3><p class="affiliate-muted">Affiliate Network-এর commission statement CSV Import করে Order ও payout status ট্র্যাক করুন।</p></div><button type="button" id="commissionTemplate">Download Commission CSV Template</button></div>
        <div class="affiliate-grid">
          <article class="affiliate-card"><span>মোট Commission</span><strong id="commissionTotal">—</strong></article>
          <article class="affiliate-card"><span>Pending</span><strong id="commissionPending">—</strong></article>
          <article class="affiliate-card"><span>Approved</span><strong id="commissionApproved">—</strong></article>
          <article class="affiliate-card"><span>Paid</span><strong id="commissionPaid">—</strong></article>
        </div>
        <label style="display:block;margin:12px 0">Affiliate Commission CSV File <input id="commissionCsvFile" type="file" accept=".csv,text/csv"></label>
        <p class="affiliate-muted">প্রয়োজনীয় কলাম: platform, order_id, commission_amount। ঐচ্ছিক: order_date, product_name, product_id, sale_amount, currency, status, click_ref।</p>
        <p class="affiliate-muted" id="commissionCsvSummary">এখনো কোনো Commission CSV নির্বাচন করা হয়নি।</p>
        <div class="affiliate-table-wrap"><table class="affiliate-table"><thead id="commissionPreviewHead"><tr><th>Preview</th></tr></thead><tbody id="commissionPreviewRows"><tr><td>CSV নির্বাচন করলে preview দেখা যাবে।</td></tr></tbody></table></div>
        <div class="affiliate-toolbar" style="justify-content:flex-start;margin-top:12px"><button type="button" id="commissionImport" disabled>Import Commissions</button><button type="button" id="commissionClear" disabled>Clear</button><button type="button" id="commissionExport">Export Commission CSV</button></div>
        <p class="affiliate-muted" id="commissionMessage" role="status"></p>
        <h3 style="margin-top:22px">Commission Records</h3>
        <div class="affiliate-table-wrap"><table class="affiliate-table"><thead><tr><th>Order Date</th><th>Order ID</th><th>Product</th><th>Platform</th><th>Sale</th><th>Commission</th><th>Status</th><th>Update Status / Actions</th></tr></thead><tbody id="commissionRows"><tr><td colspan="7">লোড হচ্ছে…</td></tr></tbody></table></div>
      </div>
      <p class="affiliate-muted" id="affiliateMessage" role="status"></p>
    `;
    storeView.insertAdjacentElement("afterend", view);

    nav.addEventListener("click", showAffiliateView);
    $("affiliateRefresh").addEventListener("click", loadAnalytics);
    $("affiliateDateRange").addEventListener("change", loadAnalytics);
    $("affiliateExport").addEventListener("click", exportCsv);
    $("commissionTemplate").addEventListener("click", downloadCommissionTemplate);
    $("commissionCsvFile").addEventListener("change", e => handleCommissionCsv(e.target.files?.[0]));
    $("commissionImport").addEventListener("click", importCommissions);
    $("commissionClear").addEventListener("click", clearCommissionCsv);
    $("commissionExport").addEventListener("click", exportCommissions);
  }

  function showAffiliateView() {
    document.querySelectorAll(".view").forEach(v => v.hidden = v.id !== "view-affiliate");
    document.querySelectorAll(".nav-item").forEach(b => b.classList.toggle("active", b.dataset.view === "affiliate"));
    $("pageTitle").textContent = "Affiliate Click Analytics";
    loadAnalytics();
  }

  function getRange() {
    const value = $("affiliateDateRange").value;
    if (value === "all") return null;
    const now = new Date();
    const start = new Date(now);
    if (value === "today") start.setHours(0, 0, 0, 0);
    else {
      start.setDate(start.getDate() - (Number(value) - 1));
      start.setHours(0, 0, 0, 0);
    }
    return start.toISOString();
  }

  async function verifyAdmin() {
    const { data: sessionData, error: sessionError } = await analyticsClient.auth.getSession();
    if (sessionError) throw sessionError;
    const user = sessionData?.session?.user;
    if (!user) throw new Error("Admin session পাওয়া যায়নি। আবার লগইন করুন।");
    const { data, error } = await analyticsClient.from("admin_users")
      .select("is_active").eq("user_id", user.id).maybeSingle();
    if (error) throw error;
    if (!data?.is_active) throw new Error("এই অ্যাকাউন্টের Admin অনুমতি নেই।");
  }

  async function fetchAllRows(startIso) {
    const pageSize = 1000;
    let all = [];
    for (let offset = 0; ; offset += pageSize) {
      let query = analyticsClient.from("affiliate_clicks")
        .select("product_id,product_name,platform,destination_url,clicked_at")
        .order("clicked_at", { ascending: false })
        .range(offset, offset + pageSize - 1);
      if (startIso) query = query.gte("clicked_at", startIso);
      const { data, error } = await query;
      if (error) throw error;
      const batch = data || [];
      all = all.concat(batch);
      if (batch.length < pageSize) break;
    }
    return all;
  }

  function addRow(tbody, values, linkIndex = -1) {
    const tr = document.createElement("tr");
    values.forEach((value, index) => {
      const td = document.createElement("td");
      if (index === linkIndex && value) {
        const a = document.createElement("a");
        a.href = value;
        a.target = "_blank";
        a.rel = "noopener noreferrer";
        a.textContent = "Open link";
        td.append(a);
      } else td.textContent = value || "—";
      tr.append(td);
    });
    tbody.append(tr);
  }

  function drawTrend(rows) {
    const svg = $("affiliateTrendChart");
    svg.replaceChildren();
    const range = $("affiliateDateRange").value;
    const dayCount = range === "today" ? 1 : range === "7" ? 7 : range === "30" ? 30 : 14;
    const days = [];
    const today = new Date();
    for (let i = dayCount - 1; i >= 0; i--) {
      const d = new Date(today);
      d.setDate(d.getDate() - i);
      days.push(d);
    }
    const counts = new Map(days.map(d => [d.toLocaleDateString(), 0]));
    rows.forEach(r => {
      if (!r.clicked_at) return;
      const key = new Date(r.clicked_at).toLocaleDateString();
      if (counts.has(key)) counts.set(key, counts.get(key) + 1);
    });
    if (range === "all") {
      counts.clear();
      rows.forEach(r => {
        if (!r.clicked_at) return;
        const d = new Date(r.clicked_at);
        const key = d.toLocaleDateString();
        counts.set(key, (counts.get(key) || 0) + 1);
      });
      const entries = [...counts.entries()].slice(-14);
      entries.forEach(([label], i) => {
        const d = new Date(label);
        if (!Number.isNaN(d.getTime())) days[i] = d;
      });
      const values = entries.map(x => x[1]);
      drawSvg(values, entries.map(x => x[0]), svg);
      return;
    }
    drawSvg(days.map(d => counts.get(d.toLocaleDateString()) || 0),
      days.map(d => d.toLocaleDateString(undefined, { month: "short", day: "numeric" })), svg);
  }

  function drawSvg(values, labels, svg) {
    const ns = "http://www.w3.org/2000/svg";
    const make = (tag, attrs, content) => {
      const node = document.createElementNS(ns, tag);
      Object.entries(attrs || {}).forEach(([k,v]) => node.setAttribute(k, v));
      if (content !== undefined) node.textContent = content;
      return node;
    };
    const width = 900, height = 260, left = 42, right = 18, top = 18, bottom = 42;
    const plotW = width - left - right, plotH = height - top - bottom;
    const max = Math.max(1, ...values);
    [0, .5, 1].forEach(frac => {
      const y = top + plotH * frac;
      svg.append(make("line", { x1:left, y1:y, x2:width-right, y2:y, class:"gridline" }));
      svg.append(make("text", { x:4, y:y+4 }, String(Math.round(max * (1-frac)))));
    });
    if (!values.length) {
      svg.append(make("text", { x:width/2, y:height/2, "text-anchor":"middle" }, "এখনো কোনো click নেই"));
      return;
    }
    const points = values.map((v,i) => {
      const x = values.length === 1 ? left + plotW/2 : left + i * plotW/(values.length-1);
      const y = top + plotH - (v/max)*plotH;
      return [x,y,v];
    });
    svg.append(make("polyline", { points:points.map(p=>`${p[0]},${p[1]}`).join(" "), class:"trendline" }));
    points.forEach((p,i) => {
      svg.append(make("circle", { cx:p[0], cy:p[1], r:4, class:"trendpoint" }));
      if (values.length <= 14 || i === 0 || i === values.length-1 || i % 5 === 0) {
        svg.append(make("text", { x:p[0], y:height-12, "text-anchor":"middle" }, labels[i] || ""));
      }
    });
  }

  function renderAnalytics(rows) {
    activeRows = rows;
    $("affiliateTotal").textContent = rows.length.toLocaleString();
    $("affiliateLoaded").textContent = rows.length.toLocaleString();
    $("affiliatePlatforms").textContent = new Set(rows.map(r => r.platform || "Unknown")).size;
    $("affiliateProducts").textContent = new Set(rows.map(r => r.product_id || r.product_name || "Unknown")).size;

    const platformCounts = {};
    const productCounts = {};
    rows.forEach(r => {
      const platform = r.platform || "Unknown";
      platformCounts[platform] = (platformCounts[platform] || 0) + 1;
      const key = `${r.product_id || ""}::${r.product_name || "Unnamed product"}::${platform}`;
      if (!productCounts[key]) productCounts[key] = { name:r.product_name || "Unnamed product", platform, count:0 };
      productCounts[key].count++;
    });

    const platformBody = $("affiliatePlatformRows");
    platformBody.replaceChildren();
    Object.entries(platformCounts).sort((a,b)=>b[1]-a[1]).forEach(([name,count])=>addRow(platformBody,[name,count.toLocaleString()]));
    if (!platformBody.children.length) platformBody.innerHTML = '<tr><td colspan="2">এই সময়ের মধ্যে কোনো click নেই।</td></tr>';

    const topBody = $("affiliateTopRows");
    topBody.replaceChildren();
    Object.values(productCounts).sort((a,b)=>b.count-a.count).slice(0,10)
      .forEach(p=>addRow(topBody,[p.name,p.platform,p.count.toLocaleString()]));
    if (!topBody.children.length) topBody.innerHTML = '<tr><td colspan="3">এই সময়ের মধ্যে কোনো click নেই।</td></tr>';

    const recentBody = $("affiliateRecentRows");
    recentBody.replaceChildren();
    rows.slice(0,500).forEach(r=>addRow(recentBody,[
      r.clicked_at ? new Date(r.clicked_at).toLocaleString() : "—",
      r.product_name || "Unnamed product",
      r.platform || "Unknown",
      r.destination_url || ""
    ],3));
    if (!recentBody.children.length) recentBody.innerHTML = '<tr><td colspan="4">এই সময়ের মধ্যে কোনো click নেই।</td></tr>';
    $("affiliateRecentCaption").textContent = `মোট ${rows.length.toLocaleString()}টি রেকর্ড; নিচে সর্বশেষ ${Math.min(rows.length,500)}টি দেখানো হচ্ছে।`;
    drawTrend(rows);
  }

  async function loadAnalytics() {
    const msg = $("affiliateMessage");
    if (!msg) return;
    msg.textContent = "ডেটা লোড হচ্ছে…";
    $("affiliateRefresh").disabled = true;
    $("affiliateExport").disabled = true;
    try {
      await verifyAdmin();
      const rows = await fetchAllRows(getRange());
      renderAnalytics(rows);
      $("affiliateUpdated").textContent = "Updated: " + new Date().toLocaleString();
      msg.textContent = "Analytics সফলভাবে আপডেট হয়েছে।";
    } catch (error) {
      msg.textContent = "ডেটা লোড হয়নি: " + (error.message || error);
    } finally {
      $("affiliateRefresh").disabled = false;
      $("affiliateExport").disabled = false;
    }
  }

  function csvCell(value) {
    const text = String(value ?? "");
    return '"' + text.replace(/"/g, '""') + '"';
  }

  function exportCsv() {
    if (!activeRows.length) {
      $("affiliateMessage").textContent = "Export করার মতো কোনো রেকর্ড নেই।";
      return;
    }
    const header = ["clicked_at","product_id","product_name","platform","destination_url"];
    const lines = [header.map(csvCell).join(",")];
    activeRows.forEach(r => lines.push([
      r.clicked_at, r.product_id, r.product_name, r.platform, r.destination_url
    ].map(csvCell).join(",")));
    const blob = new Blob(["\uFEFF" + lines.join("\r\n")], { type:"text/csv;charset=utf-8;" });
    const url = URL.createObjectURL(blob);
    const a = document.createElement("a");
    a.href = url;
    a.download = `kini007-affiliate-clicks-${$("affiliateDateRange").value}-${new Date().toISOString().slice(0,10)}.csv`;
    document.body.append(a);
    a.click();
    a.remove();
    // Keep the object URL alive briefly so the browser can start the download.
    window.setTimeout(() => URL.revokeObjectURL(url), 2000);
    $("affiliateMessage").textContent = `${activeRows.length.toLocaleString()}টি রেকর্ড CSV ফাইলে Export হয়েছে।`;
  }

  function parseCommissionCsv(text) {
    const rows=[]; let row=[], cell="", quoted=false;
    for(let i=0;i<text.length;i++){
      const ch=text[i], next=text[i+1];
      if(ch==='"' && quoted && next==='"'){cell+='"';i++;}
      else if(ch==='"'){quoted=!quoted;}
      else if(ch===',' && !quoted){row.push(cell.trim());cell="";}
      else if((ch==="\n" || ch==="\r") && !quoted){if(ch==="\r"&&next==="\n")i++;row.push(cell.trim());if(row.some(v=>v!==""))rows.push(row);row=[];cell="";}
      else cell+=ch;
    }
    row.push(cell.trim());if(row.some(v=>v!==""))rows.push(row);
    if(quoted) throw new Error("CSV-তে quotation mark অসম্পূর্ণ।");
    if(rows.length<2) throw new Error("কমপক্ষে একটি data row-সহ CSV দিন।");
    const headers=rows[0].map(v=>v.toLowerCase().replace(/[\s-]+/g,"_"));
    return rows.slice(1).map((values,index)=>{
      const obj={};headers.forEach((h,i)=>obj[h]=values[i]??"");obj.__line=index+2;return obj;
    });
  }
  function commissionValue(row, aliases) {
    for(const key of aliases){const v=row[key];if(v!==undefined&&String(v).trim()!=="")return String(v).trim();}
    return "";
  }
  function normalizeCommissionRows(rows) {
    const valid=[],invalid=[],seen=new Set();
    rows.forEach(r=>{
      const platform=commissionValue(r,["platform","network","affiliate_network","source"]).trim();
      const orderId=commissionValue(r,["order_id","orderid","transaction_id","transactionid","sale_id","conversion_id"]);
      const commissionRaw=commissionValue(r,["commission_amount","commission","earnings","publisher_commission","commission_value"]);
      const commission=Number(commissionRaw.replace(/[,৳$£€]/g,""));
      const saleRaw=commissionValue(r,["sale_amount","order_amount","revenue","sales","subtotal"]);
      const sale=saleRaw?Number(saleRaw.replace(/[,৳$£€]/g,"")):null;
      const statusRaw=(commissionValue(r,["status","commission_status","payout_status"])||"pending").toLowerCase();
      const statusMap={pending:"pending",approved:"approved",confirmed:"approved",locked:"approved",paid:"paid",reversed:"reversed",rejected:"reversed",declined:"reversed",cancelled:"reversed",canceled:"reversed"};
      const status=statusMap[statusRaw];
      const line=r.__line||"?";
      if(!platform||!orderId||!commissionRaw||!Number.isFinite(commission)||commission<0){invalid.push(`লাইন ${line}: platform, order_id এবং বৈধ commission_amount আবশ্যক।`);return;}
      if(saleRaw&&(!Number.isFinite(sale)||sale<0)){invalid.push(`লাইন ${line}: sale_amount বৈধ নয়।`);return;}
      if(!status){invalid.push(`লাইন ${line}: status pending/approved/paid/reversed হতে হবে।`);return;}
      const key=platform.toLowerCase()+"::"+orderId.toLowerCase();
      if(seen.has(key)){invalid.push(`লাইন ${line}: একই CSV-তে duplicate order_id।`);return;}seen.add(key);
      const productId=commissionValue(r,["product_id"]);
      valid.push({platform,network_order_id:orderId,order_date:commissionValue(r,["order_date","date","transaction_date","sale_date"])||null,product_id:/^\d+$/.test(productId)?Number(productId):null,product_name:commissionValue(r,["product_name","item_name","product","item"])||null,sale_amount:sale,commission_amount:commission,currency:(commissionValue(r,["currency","currency_code"])||"USD").toUpperCase(),status,click_ref:commissionValue(r,["click_ref","sub_id","tracking_id","click_id"])||null,source_file:$("commissionCsvFile").files?.[0]?.name||null});
    });
    return {valid,invalid};
  }
  function renderCommissionPreview(rows) {
    const head=$("commissionPreviewHead"),body=$("commissionPreviewRows");head.replaceChildren();body.replaceChildren();
    const cols=["platform","network_order_id","product_name","sale_amount","commission_amount","currency","status"];
    const tr=document.createElement("tr");cols.forEach(c=>{const th=document.createElement("th");th.textContent=c;tr.append(th);});head.append(tr);
    rows.slice(0,8).forEach(r=>{const tr=document.createElement("tr");cols.forEach(c=>{const td=document.createElement("td");td.textContent=r[c]??"—";tr.append(td);});body.append(tr);});
    if(!rows.length)body.innerHTML='<tr><td colspan="7">কোনো বৈধ row নেই।</td></tr>';
  }
  async function handleCommissionCsv(file) {
    commissionPreview=[];$("commissionImport").disabled=true;$("commissionClear").disabled=!file;
    if(!file){$("commissionCsvSummary").textContent="এখনো কোনো Commission CSV নির্বাচন করা হয়নি।";return;}
    try{
      const raw=(await file.text()).replace(/^\uFEFF/,"");
      const parsed=parseCommissionCsv(raw),result=normalizeCommissionRows(parsed);
      commissionPreview=result.valid;renderCommissionPreview(result.valid);
      $("commissionCsvSummary").textContent=`মোট row: ${parsed.length} | Import করা যাবে: ${result.valid.length} | বাদ যাবে: ${result.invalid.length}${result.invalid.length?" | "+result.invalid.slice(0,3).join(" ; "):""}`;
      $("commissionImport").disabled=!result.valid.length;
      $("commissionMessage").textContent=result.valid.length?"Preview যাচাই করুন; Import এখনো করা হয়নি।":"কোনো বৈধ Commission row পাওয়া যায়নি।";
    }catch(err){$("commissionCsvSummary").textContent="CSV পড়া যায়নি।";$("commissionMessage").textContent=err.message;renderCommissionPreview([]);}
  }
  function clearCommissionCsv(){commissionPreview=[];$("commissionCsvFile").value="";$("commissionCsvSummary").textContent="এখনো কোনো Commission CSV নির্বাচন করা হয়নি।";$("commissionMessage").textContent="";$("commissionImport").disabled=true;$("commissionClear").disabled=true;renderCommissionPreview([]);}
  function downloadCommissionTemplate(){
    const content="platform,order_id,order_date,product_id,product_name,sale_amount,commission_amount,currency,status,click_ref\nAmazon,TEST-ORDER-001,2026-12-01,,Sample Product,100.00,5.00,USD,pending,subid-001\n";
    const blob=new Blob(["\uFEFF"+content],{type:"text/csv;charset=utf-8;"}),url=URL.createObjectURL(blob),a=document.createElement("a");
    a.href=url;a.download="kini007-affiliate-commission-template.csv";a.click();setTimeout(()=>URL.revokeObjectURL(url),1500);
  }
  async function importCommissions(){
    if(!commissionPreview.length)return;
    if(!confirm(`${commissionPreview.length}টি Commission Record Import করবেন? একই Platform + Order ID আগে থাকলে Duplicate হিসেবে বাদ যাবে।`))return;
    $("commissionImport").disabled=true;$("commissionClear").disabled=true;$("commissionMessage").textContent="Import হচ্ছে…";
    try{
      const {data,error}=await analyticsClient.from("affiliate_commissions").upsert(commissionPreview,{onConflict:"platform,network_order_id",ignoreDuplicates:true}).select("id");
      if(error)throw error;
      $("commissionMessage").textContent=`${data?.length??0}টি নতুন Commission Record যোগ হয়েছে। Duplicate Order ID থাকলে সেগুলো বাদ গেছে।`;
      clearCommissionCsv();await loadCommissions();
    }catch(err){$("commissionMessage").textContent="Import ব্যর্থ: "+(err.message||err);$("commissionImport").disabled=false;}
  }
  function formatMoney(value,currency){const n=Number(value||0);try{return new Intl.NumberFormat(undefined,{style:"currency",currency:currency||"USD"}).format(n);}catch{return n.toFixed(2)+" "+(currency||"USD");}}
  async function loadCommissions(){
    const body=$("commissionRows");body.innerHTML='<tr><td colspan="8">লোড হচ্ছে…</td></tr>';
    try{
      const {data,error}=await analyticsClient.from("affiliate_commissions").select("*").order("order_date",{ascending:false,nullsFirst:false}).limit(1000);
      if(error)throw error;commissionRows=data||[];
      const totals={pending:0,approved:0,paid:0,reversed:0};
      commissionRows.forEach(r=>{if(totals[r.status]!==undefined)totals[r.status]+=Number(r.commission_amount||0);});
      const currencies=[...new Set(commissionRows.map(r=>r.currency||"USD"))];
      $("commissionTotal").textContent=currencies.length===1?formatMoney(commissionRows.reduce((a,r)=>a+Number(r.commission_amount||0),0),currencies[0]):commissionRows.length+" records";
      $("commissionPending").textContent=currencies.length===1?formatMoney(totals.pending,currencies[0]):String(totals.pending);
      $("commissionApproved").textContent=currencies.length===1?formatMoney(totals.approved,currencies[0]):String(totals.approved);
      $("commissionPaid").textContent=currencies.length===1?formatMoney(totals.paid,currencies[0]):String(totals.paid);
      body.replaceChildren();
      commissionRows.forEach(r=>{
        const tr=document.createElement("tr");
        [r.order_date||"—",r.network_order_id,r.product_name||"—",r.platform,r.sale_amount==null?"—":formatMoney(r.sale_amount,r.currency),formatMoney(r.commission_amount,r.currency),r.status].forEach(v=>{const td=document.createElement("td");td.textContent=v??"—";tr.append(td);});
        const actionCell=document.createElement("td");
        const controls=document.createElement("div");controls.className="commission-status-control";
        const select=document.createElement("select");select.setAttribute("aria-label","Commission status for "+r.network_order_id);
        ["pending","approved","paid","reversed"].forEach(status=>{const option=document.createElement("option");option.value=status;option.textContent=status;option.selected=status===r.status;select.append(option);});
        const save=document.createElement("button");save.type="button";save.textContent="Save";save.addEventListener("click",()=>updateCommissionStatus(r.id,select.value,save));
        const del=document.createElement("button");del.type="button";del.textContent="Delete Record";del.className="commission-delete-button";del.addEventListener("click",()=>deleteCommissionRecord(r.id,del));
        controls.append(select,save);actionCell.append(controls,del);tr.append(actionCell);body.append(tr);
      });
      if(!commissionRows.length)body.innerHTML='<tr><td colspan="8">এখনো কোনো Commission Record নেই।</td></tr>';
    }catch(err){body.innerHTML='<tr><td colspan="8">Commission table লোড হয়নি। Supabase SQL migration চালানো হয়েছে কি না দেখুন।</td></tr>';$("commissionMessage").textContent="Commission data load error: "+(err.message||err);}
  }
  async function updateCommissionStatus(id,status,button){
    if(!["pending","approved","paid","reversed"].includes(status))return;
    const record=commissionRows.find(r=>String(r.id)===String(id));
    if(!record||record.status===status)return;
    if(record.status==="paid"&&status!=="paid"){
      $("commissionMessage").textContent="Paid Record-এর status সরাসরি পরিবর্তন করা যাবে না।";
      return;
    }
    const labels={pending:"Pending",approved:"Approved",paid:"Paid",reversed:"Reversed"};
    if(!confirm("Order "+record.network_order_id+"-এর status "+(labels[record.status]||record.status)+" থেকে "+labels[status]+" করবেন?"))return;
    button.disabled=true;
    try{
      await verifyAdmin();
      const {error}=await analyticsClient.from("affiliate_commissions").update({status}).eq("id",id);
      if(error)throw error;
      $("commissionMessage").textContent=record.network_order_id+": status "+labels[status]+" করা হয়েছে।";
      await loadCommissions();
    }catch(err){
      $("commissionMessage").textContent="Status update ব্যর্থ: "+(err.message||err);
      button.disabled=false;
    }
  }
  async function deleteCommissionRecord(id,button){
    const record=commissionRows.find(r=>String(r.id)===String(id));
    if(!record)return;
    const details="Order ID: "+record.network_order_id+"\\nPlatform: "+record.platform+"\\nCommission: "+formatMoney(record.commission_amount,record.currency)+"\\nStatus: "+record.status;
    if(!confirm("এই Commission Record স্থায়ীভাবে মুছে ফেলবেন?\\n\\n"+details+"\\n\\nএই কাজ Undo করা যাবে না।"))return;
    if(record.status==="paid"&&!confirm("সতর্কতা: এটি একটি PAID record। Payout history থেকে এই রেকর্ড মুছে যাবে। নিশ্চিতভাবে Delete করবেন?"))return;
    button.disabled=true;
    try{
      await verifyAdmin();
      const {data,error}=await analyticsClient.from("affiliate_commissions").delete().eq("id",id).select("id");
      if(error)throw error;
      if(!data?.length)throw new Error("রেকর্ড মুছতে পারেনি। Supabase DELETE permission / RLS policy পরীক্ষা করুন।");
      $("commissionMessage").textContent=record.network_order_id+": Commission Record মুছে ফেলা হয়েছে।";
      await loadCommissions();
    }catch(err){
      $("commissionMessage").textContent="Delete ব্যর্থ: "+(err.message||err);
      button.disabled=false;
    }
  }

  function exportCommissions(){
    if(!commissionRows.length){$("commissionMessage").textContent="Export করার মতো Commission Record নেই।";return;}
    const cols=["platform","network_order_id","order_date","product_id","product_name","sale_amount","commission_amount","currency","status","click_ref"];
    const cell=v=>'"'+String(v??"").replace(/"/g,'""')+'"';
    const lines=[cols.map(cell).join(",")];commissionRows.forEach(r=>lines.push(cols.map(c=>cell(r[c])).join(",")));
    const blob=new Blob(["\uFEFF"+lines.join("\r\n")],{type:"text/csv;charset=utf-8;"}),url=URL.createObjectURL(blob),a=document.createElement("a");
    a.href=url;a.download="kini007-affiliate-commissions.csv";a.click();setTimeout(()=>URL.revokeObjectURL(url),1500);
  }

  function init() {
    if (!cfg.url || !cfg.publishableKey || !supabaseLib?.createClient) return;
    analyticsClient = supabaseLib.createClient(cfg.url, cfg.publishableKey, {
      auth: { persistSession:true, autoRefreshToken:true, detectSessionInUrl:true }
    });
    addStyles();
    buildView();
    loadCommissions();
  }

  let attempts = 0;
  const timer = setInterval(() => {
    attempts++;
    if ($("appShell") && $("view-stores")) {
      clearInterval(timer);
      init();
    } else if (attempts > 40) clearInterval(timer);
  }, 250);
})();
