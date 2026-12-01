(() => {
  "use strict";
  const cfg = window.KINIOO7_SUPABASE || {};
  const clientLib = window.supabase;
  const $ = (id) => document.getElementById(id);
  const loginShell = $("loginShell"), appShell = $("appShell");
  let db = null, currentUser = null, products = [], stores = [], categories = [];
  let csvRows = [];
let csvValidRows = [];
  const showMessage = (id, msg, ok=false) => { const el=$(id); if(el){el.textContent=msg;el.style.color=ok?"#087b5e":"#c24141";} };
  const globalMessage = (msg) => { const el=$("globalMessage");el.hidden=!msg;el.textContent=msg||""; };
  const esc = (s) => String(s ?? "").replace(/[&<>"']/g, c=>({"&":"&amp;","<":"&lt;",">":"&gt;",'"':"&quot;","'":"&#39;"}[c]));
  const safeWebUrl = (s) => { try { const u=new URL(String(s||"")); return ["https:","http:"].includes(u.protocol)?u.href:""; } catch { return ""; } };
  const isAdmin = async (user) => {
    const {data,error}=await db.from("admin_users").select("user_id,is_active").eq("user_id",user.id).maybeSingle();
    if(error) throw error;
    return !!(data && data.is_active);
  };
  async function enter(user){
    currentUser=user;
    let allowed=false;
    try { allowed=await isAdmin(user); } catch(err) { throw new Error("অ্যাডমিন অনুমতি যাচাই করা যায়নি। SQL setup এবং admin_users entry পরীক্ষা করুন। "+err.message); }
    if(!allowed){await db.auth.signOut();throw new Error("এই অ্যাকাউন্ট Admin হিসেবে অনুমোদিত নয়। নির্দিষ্ট Admin account-টি admin_users টেবিলে যোগ করতে হবে।");}
    loginShell.hidden=true;appShell.hidden=false;$('adminEmail').textContent=user.email||"Admin";
    await refreshAll();
  }
  async function refreshAll(){ globalMessage(""); await Promise.all([loadProducts(),loadStores(),loadCategories()]); updateStats(); }
  async function loadProducts(){
    const {data,error}=await db.from("products").select("id,name,description,category,subcategory,category_id,brand,price,currency,image_url,product_url,platform,region,is_active,created_at").order("created_at",{ascending:false}).limit(1000);
    if(error) throw error; products=data||[]; renderProducts(); renderCategories(); updateStats();
  }
  async function loadStores(){
    const {data,error}=await db.from("stores").select("id,name,website_url,integration_type,affiliate_url,notes,is_active,created_at").order("created_at",{ascending:false});
    if(error) throw error; stores=data||[]; renderStores(); fillStoreOptions(); updateStats();
  }
  function updateStats(){
    $('statProducts').textContent=products.length;$('statActive').textContent=products.filter(p=>p.is_active).length;$('statStores').textContent=stores.length;$('statBD').textContent=products.filter(p=>String(p.region||"").toLowerCase().includes("bangladesh")).length;
  }
  function renderProducts(){
    const q=$('productSearch').value.trim().toLocaleLowerCase();
    const list=products.filter(p=>[p.name,p.brand,p.platform,p.category,p.subcategory,categoryPath(categories.find(item=>String(item.id)===String(p.category_id))||{name:""})].join(" ").toLocaleLowerCase().includes(q));
    $('productTotal').textContent=`${list.length} টি পণ্য`;
    const tbody=$('productRows');tbody.replaceChildren();
    if(!list.length){const tr=document.createElement('tr');const td=document.createElement('td');td.colSpan=6;td.textContent='কোনো পণ্য পাওয়া যায়নি।';tr.append(td);tbody.append(tr);return;}
    list.forEach(p=>{
      const tr=document.createElement('tr');
      const name=document.createElement('td');name.innerHTML=`<strong>${esc(p.name)}</strong><span class="subtext">${esc(p.brand||'')}</span>`;
      const cat=document.createElement('td');const assigned=categories.find(item=>String(item.id)===String(p.category_id));cat.textContent=assigned?categoryPath(assigned):(p.category||'—');
      const price=document.createElement('td');price.textContent=p.price==null?'—':`${Number(p.price).toLocaleString()} ${p.currency||'BDT'}`;
      const platform=document.createElement('td');platform.textContent=p.platform||'—';
      const state=document.createElement('td');state.innerHTML=p.is_active?'<span class="status-pill">Active</span>':'<span class="status-pill off">Inactive</span>';
      const actions=document.createElement('td');actions.className='row-actions';
      const edit=document.createElement('button');edit.textContent='Edit';edit.addEventListener('click',()=>openProduct(p));
      const toggle=document.createElement('button');toggle.textContent=p.is_active?'Hide':'Show';toggle.addEventListener('click',()=>toggleProduct(p));
      const del=document.createElement('button');del.textContent='Delete';del.className='delete';del.addEventListener('click',()=>deleteProduct(p));
      actions.append(edit,toggle,del);tr.append(name,cat,price,platform,state,actions);tbody.append(tr);
    });
  }
  function renderStores(){
    const grid=$('storeGrid');grid.replaceChildren();
    if(!stores.length){const e=document.createElement('div');e.className='empty-state';e.textContent='এখনো কোনো স্টোর যোগ করা হয়নি। “নতুন স্টোর” থেকে শুরু করুন।';grid.append(e);return;}
    stores.forEach(s=>{
      const card=document.createElement('article');card.className='store-card';
      const h=document.createElement('h3');h.textContent=s.name;
      const a=document.createElement('a');a.href=safeWebUrl(s.website_url)||'#';a.target='_blank';a.rel='noopener noreferrer';a.textContent=s.website_url;
      const meta=document.createElement('div');meta.className='store-meta';
      const tag=document.createElement('span');tag.className='tag';tag.textContent=({manual:'Manual',affiliate:'Affiliate',csv:'CSV / Feed',api:'Official API'})[s.integration_type]||s.integration_type;
      const state=document.createElement('span');state.className=s.is_active?'status-pill':'status-pill off';state.textContent=s.is_active?'Active':'Inactive';meta.append(tag,state);
      const note=document.createElement('p');note.className='subtext';note.textContent=s.notes||'কোনো নোট নেই।';
      card.append(h,a,meta,note);grid.append(card);
    });
  }
  function fillStoreOptions(){const dl=$('storeOptions');dl.replaceChildren();stores.filter(s=>s.is_active).forEach(s=>{const o=document.createElement('option');o.value=s.name;dl.append(o);});}
  async function loadCategories() {
    const { data, error } = await db.from("product_categories")
      .select("id,name,slug,parent_id,description,sort_order,is_active,created_at")
      .order("sort_order", { ascending: true }).order("name", { ascending: true });
    if (error) throw error;
    categories = data || [];
    renderCategories();
    renderProducts();
    fillCategorySelects();
  }
  function categoryDepth(item) {
    let depth = 0, parentId = item.parent_id, guard = 0;
    while (parentId && guard++ < 4) {
      const parent = categories.find(row => String(row.id) === String(parentId));
      if (!parent) break;
      depth++; parentId = parent.parent_id;
    }
    return depth;
  }
  function categoryPath(item) {
    const names = [item.name];
    let parentId = item.parent_id, guard = 0;
    while (parentId && guard++ < 4) {
      const parent = categories.find(row => String(row.id) === String(parentId));
      if (!parent) break;
      names.unshift(parent.name); parentId = parent.parent_id;
    }
    return names.join(" › ");
  }
  function fillCategorySelects(selectedId) {
    const productSelect = $("pCategoryId"), parentSelect = $("cParent");
    if (productSelect) {
      productSelect.replaceChildren(new Option("— Category নির্বাচন করুন —", ""));
      categories.filter(item => item.is_active && item.parent_id == null).forEach(item => {
        productSelect.add(new Option(item.name, String(item.id)));
      });
      if (selectedId != null) productSelect.value = String(selectedId);
    }
    if (parentSelect) {
      parentSelect.replaceChildren(new Option("— Main Category (no parent) —", ""));
      categories.forEach(item => parentSelect.add(new Option(categoryPath(item), String(item.id))));
    }
  }
  function renderCategories() {
    const tbody = $("categoryRows");
    if (!tbody) return;
    const query = ($("categorySearch")?.value || "").trim().toLowerCase();
    const counts = new Map();
    products.forEach(product => {
      let current = categories.find(item => String(item.id) === String(product.category_id));
      let guard = 0;
      while (current && guard++ < 4) {
        counts.set(String(current.id), (counts.get(String(current.id)) || 0) + 1);
        current = current.parent_id
          ? categories.find(item => String(item.id) === String(current.parent_id))
          : null;
      }
    });
    const visible = categories.filter(item => !query ||
      [item.name, item.slug, categoryPath(item)].join(" ").toLowerCase().includes(query));
    $("categoryTotal").textContent = visible.length + " / " + categories.length + " categories";
    tbody.replaceChildren();
    visible.forEach(item => {
      const tr = document.createElement("tr");
      const name = document.createElement("td");
      name.innerHTML = '<span class="category-depth" style="--depth:' + categoryDepth(item) + '"></span><span class="category-level">L' + (categoryDepth(item)+1) + '</span> <strong>' + esc(item.name) + '</strong>';
      const slug = document.createElement("td"); slug.innerHTML = '<span class="category-slug">' + esc(item.slug) + '</span>';
      const count = document.createElement("td"); count.textContent = counts.get(String(item.id)) || 0;
      const state = document.createElement("td"); state.innerHTML = item.is_active ? '<span class="status-pill">Active</span>' : '<span class="status-pill off">Hidden</span>';
      const actions = document.createElement("td"); actions.className = "category-actions";
      const edit = document.createElement("button"); edit.textContent = "Edit"; edit.addEventListener("click", () => openCategory(item));
      const toggle = document.createElement("button"); toggle.textContent = item.is_active ? "Hide" : "Show"; toggle.addEventListener("click", () => toggleCategory(item));
      const del = document.createElement("button"); del.textContent = "Delete"; del.className = "danger"; del.addEventListener("click", () => deleteCategory(item));
      actions.append(edit, toggle, del); tr.append(name, slug, count, state, actions); tbody.append(tr);
    });
  }
  function openCategory(item) {
    $("categoryForm").reset(); $("categoryId").value = "";
    fillCategorySelects(); $("cActive").checked = true; $("cSort").value = "100";
    $("categoryModalTitle").textContent = item ? "Edit Category" : "New Category";
    if (item) {
      $("categoryId").value = item.id; $("cName").value = item.name; $("cSlug").value = item.slug;
      $("cParent").value = item.parent_id || ""; $("cDescription").value = item.description || "";
      $("cSort").value = item.sort_order || 0; $("cActive").checked = !!item.is_active;
    }
    showMessage("categoryMessage", "", true); openModal("categoryModal");
  }
  async function saveCategory(event) {
    event.preventDefault();
    const id = $("categoryId").value, parentId = $("cParent").value || null;
    if (id && parentId === id) { showMessage("categoryMessage", "নিজেকেই Parent Category করা যাবে না।"); return; }
    const parent = parentId ? categories.find(item => String(item.id) === String(parentId)) : null;
    if (parent && categoryDepth(parent) >= 2) { showMessage("categoryMessage", "সর্বোচ্চ তিনটি স্তর অনুমোদিত।"); return; }
    let ancestor = parent, cycleGuard = 0;
    while (ancestor && cycleGuard++ < 4) {
      if (id && String(ancestor.id) === String(id)) { showMessage("categoryMessage", "নিজের Descendant-কে Parent করা যাবে না।"); return; }
      ancestor = ancestor.parent_id ? categories.find(item => String(item.id) === String(ancestor.parent_id)) : null;
    }
    const slug = $("cSlug").value.trim().toLowerCase();
    if (!/^[a-z0-9]+(?:-[a-z0-9]+)*$/.test(slug)) { showMessage("categoryMessage", "Slug ইংরেজি ছোট হাতের অক্ষর, সংখ্যা ও hyphen দিয়ে লিখুন।"); return; }
    const payload = { name: $("cName").value.trim(), slug, parent_id: parentId,
      description: $("cDescription").value.trim() || null,
      sort_order: Number($("cSort").value || 0), is_active: $("cActive").checked };
    $("saveCategoryBtn").disabled = true;
    const result = id
      ? await db.from("product_categories").update(payload).eq("id", id)
      : await db.from("product_categories").insert(payload);
    $("saveCategoryBtn").disabled = false;
    if (result.error) { showMessage("categoryMessage", "সংরক্ষণ হয়নি: " + result.error.message); return; }
    closeModal("categoryModal"); await loadCategories(); globalMessage("Category সংরক্ষণ হয়েছে।");
  }
  async function toggleCategory(item) {
    const { error } = await db.from("product_categories").update({ is_active: !item.is_active }).eq("id", item.id);
    if (error) { globalMessage("Category পরিবর্তন হয়নি: " + error.message); return; }
    await loadCategories();
  }
  async function deleteCategory(item) {
    const hasChildren = categories.some(child => String(child.parent_id) === String(item.id));
    const hasProducts = products.some(product => String(product.category_id) === String(item.id));
    if (hasChildren || hasProducts) { globalMessage("এই Category-তে Subcategory বা Product আছে। আগে সেগুলো অন্যত্র সরান।"); return; }
    if (!confirm('"' + item.name + '" Category মুছে ফেলবেন?')) return;
    const { error } = await db.from("product_categories").delete().eq("id", item.id);
    if (error) { globalMessage("Category মুছে ফেলা যায়নি: " + error.message); return; }
    await loadCategories(); globalMessage("Category মুছে ফেলা হয়েছে।");
  }

  function showView(view){if(view==='categories')loadCategories().catch(err=>globalMessage('Category লোড হয়নি: '+err.message));document.querySelectorAll('.view').forEach(v=>v.hidden=v.id!==`view-${view}`);document.querySelectorAll('.nav-item').forEach(b=>b.classList.toggle('active',b.dataset.view===view));$('pageTitle').textContent=({overview:'ড্যাশবোর্ড',products:'পণ্য পরিচালনা',categories:'Category Management',stores:'স্টোর সংযোগ',import:'CSV Import'})[view]||'ড্যাশবোর্ড';}
  function openModal(id){$(id).hidden=false;} function closeModal(id){$(id).hidden=true;}
  function resetProductForm(){ $('productForm').reset();$('productId').value='';$('pActive').checked=true;fillCategorySelects();$('productModalTitle').textContent='নতুন পণ্য যোগ করুন';showMessage('productMessage','',true); }
  function openProduct(p=null){resetProductForm();if(p){$('productId').value=p.id;$('pName').value=p.name||'';$('pDescription').value=p.description||'';const assigned=categories.find(item=>String(item.id)===String(p.category_id));const mainCategory=assigned&&window.KINI007CatalogMapping?window.KINI007CatalogMapping.rootOf(assigned,categories):assigned;$('pCategoryId').value=mainCategory?String(mainCategory.id):'';$('pBrand').value=p.brand||'';$('pPrice').value=p.price??'';$('pCurrency').value=p.currency||'BDT';$('pRegion').value=p.region||'Bangladesh';$('pPlatform').value=p.platform||'';$('pImage').value=p.image_url||'';$('pUrl').value=p.product_url||'';$('pActive').checked=!!p.is_active;$('productModalTitle').textContent='পণ্য পরিবর্তন করুন';}openModal('productModal'); }
  async function saveProduct(e){e.preventDefault();const id=$('productId').value;const image=safeWebUrl($('pImage').value),url=safeWebUrl($('pUrl').value);if($('pImage').value&&!image){showMessage('productMessage','সঠিক http/https Image URL দিন।');return;}if($('pUrl').value&&!url){showMessage('productMessage','সঠিক http/https Shopping URL দিন।');return;}
    const selectedCategory=categories.find(item=>String(item.id)===$('pCategoryId').value && item.is_active && item.parent_id==null);
    if(!selectedCategory){showMessage('productMessage','একটি সক্রিয় Main Category নির্বাচন করুন।');return;}
    const payload={name:$('pName').value.trim(),description:$('pDescription').value.trim()||null,category:selectedCategory.slug,subcategory:null,category_id:selectedCategory.id,brand:$('pBrand').value.trim()||null,price:$('pPrice').value===''?null:Number($('pPrice').value),currency:$('pCurrency').value,image_url:image||null,product_url:url||null,platform:$('pPlatform').value.trim()||null,region:$('pRegion').value,is_active:$('pActive').checked};
    $('saveProductBtn').disabled=true;showMessage('productMessage','সংরক্ষণ হচ্ছে…',true);
    const result=id?await db.from('products').update(payload).eq('id',id):await db.from('products').insert(payload);
    $('saveProductBtn').disabled=false;if(result.error){showMessage('productMessage','সংরক্ষণ হয়নি: '+result.error.message);return;}
    closeModal('productModal');await loadProducts();globalMessage(id?'পণ্যের তথ্য আপডেট হয়েছে।':'নতুন পণ্য যোগ হয়েছে।');
  }
  async function toggleProduct(p){const {error}=await db.from('products').update({is_active:!p.is_active}).eq('id',p.id);if(error){globalMessage('পরিবর্তন করা যায়নি: '+error.message);return;}await loadProducts();}
  async function deleteProduct(p){if(!confirm(`“${p.name}” পণ্যটি মুছে ফেলবেন?`))return;const {error}=await db.from('products').delete().eq('id',p.id);if(error){globalMessage('মুছে ফেলা যায়নি: '+error.message);return;}await loadProducts();globalMessage('পণ্য মুছে ফেলা হয়েছে।');}
  async function saveStore(e){e.preventDefault();const website=safeWebUrl($('sUrl').value),affiliate=safeWebUrl($('sAffiliate').value);if(!website){showMessage('storeMessage','সঠিক Store Website URL দিন।');return;}if($('sAffiliate').value&&!affiliate){showMessage('storeMessage','সঠিক Affiliate URL দিন।');return;}
    const payload={name:$('sName').value.trim(),website_url:website,integration_type:$('sType').value,affiliate_url:affiliate||null,notes:$('sNotes').value.trim()||null,is_active:$('sActive').checked};$('saveStoreBtn').disabled=true;showMessage('storeMessage','সংরক্ষণ হচ্ছে…',true);
    const {error}=await db.from('stores').insert(payload);$('saveStoreBtn').disabled=false;if(error){showMessage('storeMessage','স্টোর সংরক্ষণ হয়নি: '+error.message);return;}$('storeForm').reset();$('sActive').checked=true;closeModal('storeModal');await loadStores();globalMessage('নতুন স্টোর যোগ হয়েছে।');
  }
  function parseCsv(text){
    const rows=[];let row=[],field='',quoted=false;
    for(let i=0;i<text.length;i++){
      const c=text[i],next=text[i+1];
      if(quoted){if(c==='"'&&next==='"'){field+='"';i++;}else if(c==='"'){quoted=false;}else{field+=c;}}
      else if(c==='"'){quoted=true;}
      else if(c===','){row.push(field);field='';}
      else if(c==='\n'){row.push(field);rows.push(row);row=[];field='';}
      else if(c!=='\r'){field+=c;}
    }
    if(field.length||row.length){row.push(field);rows.push(row);}
    return rows.filter(r=>r.some(v=>String(v).trim()!==''));
  }
  const headerAliases={name:['name','product_name','title','পণ্যের নাম','নাম'],description:['description','details','বিবরণ'],category:['category','category_slug','ক্যাটাগরি'],subcategory:['subcategory','subcategory_slug','sub_category'],category_id:['category_id'],brand:['brand','ব্র্যান্ড'],price:['price','দাম'],currency:['currency','মুদ্রা'],platform:['platform','store','store_name','স্টোর'],region:['region','অঞ্চল'],image_url:['image_url','image','imageurl','ছবির লিংক'],product_url:['product_url','affiliate_url','shopping_url','url','লিংক'],is_active:['is_active','active','সক্রিয়']};
  function normalizeCsvRow(headers,values){const raw={};headers.forEach((h,i)=>raw[String(h||'').replace(/^\uFEFF/,'').trim().toLowerCase()]=String(values[i]??'').trim());const out={};for(const [key,aliases] of Object.entries(headerAliases)){const found=aliases.find(a=>raw[a]!==undefined);if(found!==undefined)out[key]=raw[found];}return out;}
  function csvBoolean(v){return !['false','0','no','না','inactive','off'].includes(String(v||'').trim().toLowerCase());}
  function prepareCsvRows(parsed){
    if(parsed.length<2)throw new Error('CSV-তে header এবং অন্তত একটি product row থাকতে হবে।');
    if(!categories.length)throw new Error('আগে Category System SQL migration চালিয়ে Category লোড করুন।');
    if(!window.KINI007CatalogMapping)throw new Error('Shared category mapping module লোড হয়নি।');
    const headers=parsed[0].map(h=>String(h||'').replace(/^\uFEFF/,'').trim().toLowerCase());
    if(!headers.some(h=>headerAliases.name.includes(h)))throw new Error('CSV-তে name অথবা product_name column পাওয়া যায়নি।');
    const valid=[],invalid=[];
    parsed.slice(1).forEach((values,index)=>{
      const r=normalizeCsvRow(headers,values),line=index+2;
      if(!r.name){invalid.push(`লাইন ${line}: name খালি`);return;}
      let price=null;
      if(r.price!==undefined&&r.price!==''){price=Number(r.price.replace(/[,৳$ ]/g,''));if(!Number.isFinite(price)||price<0){invalid.push(`লাইন ${line}: price সঠিক নয়`);return;}}
      const image=r.image_url?safeWebUrl(r.image_url):'',url=r.product_url?safeWebUrl(r.product_url):'';
      if(r.image_url&&!image){invalid.push(`লাইন ${line}: image_url সঠিক নয়`);return;}
      if(r.product_url&&!url){invalid.push(`লাইন ${line}: product_url সঠিক নয়`);return;}
      const resolved=window.KINI007CatalogMapping.resolve({category:r.category,subcategory:r.subcategory,category_id:r.category_id},categories);
      const category=resolved?window.KINI007CatalogMapping.rootOf(resolved,categories):null;
      if(!category || category.parent_id!=null || !category.is_active){invalid.push(`লাইন ${line}: সক্রিয় Main Category match হয়নি (${r.category||r.category_id||'খালি'}). category-তে Main Category slug দিন।`);return;}
      const mapping={category:category.slug,subcategory:null,category_id:category.id};
      valid.push({name:r.name.slice(0,180),description:r.description||null,...mapping,brand:r.brand||null,price,currency:(r.currency||'BDT').toUpperCase(),platform:r.platform||null,region:r.region||'Bangladesh',image_url:image||null,product_url:url||null,is_active:csvBoolean(r.is_active)});
    });
    return {valid,invalid};
  }
  function renderCsvPreview(){const head=$('csvPreviewHead'),body=$('csvPreviewRows');head.replaceChildren();body.replaceChildren();if(!csvRows.length){head.innerHTML='<tr><th>Preview</th></tr>';body.innerHTML='<tr><td>CSV ফাইল নির্বাচন করলে এখানে preview দেখা যাবে।</td></tr>';return;}const columns=['name','category','brand','price','currency','platform','region','image_url','product_url','is_active'];const trh=document.createElement('tr');columns.forEach(c=>{const th=document.createElement('th');th.textContent=c;trh.append(th);});head.append(trh);csvRows.slice(0,8).forEach(r=>{const tr=document.createElement('tr');columns.forEach(c=>{const td=document.createElement('td');td.textContent=r[c]??'';tr.append(td);});body.append(tr);});}
  async function handleCsvFile(file){csvRows=[];csvValidRows=[];$('importCsvBtn').disabled=true;$('clearCsvBtn').disabled=true;showMessage('csvMessage','',true);if(!file)return;if(!file.name.toLowerCase().endsWith('.csv')){showMessage('csvMessage','শুধু .csv ফাইল নির্বাচন করুন।');return;}try{const text=(await file.text()).replace(/^\uFEFF/,'');const parsed=parseCsv(text);const result=prepareCsvRows(parsed);csvValidRows=result.valid;csvRows=result.valid.slice(0,8);renderCsvPreview();$('csvSummary').textContent=`মোট data row: ${Math.max(0,parsed.length-1)} | Import করা যাবে: ${result.valid.length} | বাদ যাবে: ${result.invalid.length}${result.invalid.length?` | প্রথম সমস্যা: ${result.invalid.slice(0,3).join(' ; ')}`:''}`;$('importCsvBtn').disabled=!csvValidRows.length;$('clearCsvBtn').disabled=false;showMessage('csvMessage',result.valid.length?'Preview ঠিক আছে। Import করার আগে তথ্যগুলো দেখে নিন।':'কোনো বৈধ product row পাওয়া যায়নি।',!!result.valid.length);}catch(err){renderCsvPreview();$('csvSummary').textContent='CSV পড়া যায়নি।';showMessage('csvMessage',err.message);}}
  async function importCsv(){if(!csvValidRows.length)return;if(!confirm(`${csvValidRows.length}টি পণ্য Database-এ যোগ করবেন? একই নামের পণ্য থাকলেও নতুন row তৈরি হতে পারে।`))return;$('importCsvBtn').disabled=true;$('clearCsvBtn').disabled=true;showMessage('csvMessage','Import শুরু হচ্ছে…',true);let inserted=0;const errors=[];for(let i=0;i<csvValidRows.length;i+=100){const chunk=csvValidRows.slice(i,i+100);const {error}=await db.from('products').insert(chunk);if(error){errors.push(`Batch ${Math.floor(i/100)+1}: ${error.message}`);break;}inserted+=chunk.length;showMessage('csvMessage',`${inserted}/${csvValidRows.length}টি পণ্য Import হয়েছে…`,true);}await loadProducts();if(errors.length){showMessage('csvMessage',`${inserted}টি পণ্য Import হয়েছে, কিন্তু বাকি অংশে সমস্যা: ${errors[0]}`);}else{showMessage('csvMessage',`সফল! ${inserted}টি পণ্য Import হয়েছে।`,true);$('csvSummary').textContent=`সম্পন্ন: ${inserted}টি পণ্য Database-এ যোগ হয়েছে।`;csvValidRows=[];$('csvFileInput').value='';$('importCsvBtn').disabled=true;$('clearCsvBtn').disabled=true;}}
  function downloadCsvTemplate(){const content='name,description,category,brand,price,currency,platform,region,image_url,product_url,is_active\n"Sample Product","Short description",mobile-phones,Brand,1200,BDT,"Daraz Bangladesh",Bangladesh,https://example.com/image.jpg,https://example.com/product,true\n';const blob=new Blob(['\uFEFF'+content],{type:'text/csv;charset=utf-8;'});const url=URL.createObjectURL(blob);const a=document.createElement('a');a.href=url;a.download='kini007-product-import-template.csv';a.click();URL.revokeObjectURL(url);}
  function clearCsv(){csvRows=[];csvValidRows=[];$('csvFileInput').value='';$('csvSummary').textContent='এখনো কোনো CSV ফাইল নির্বাচন করা হয়নি।';renderCsvPreview();$('importCsvBtn').disabled=true;$('clearCsvBtn').disabled=true;showMessage('csvMessage','',true);}
  async function logout(){await db.auth.signOut();location.reload();}
  async function boot(){
    if(!cfg.url||!cfg.publishableKey||!clientLib?.createClient){showMessage('loginMessage','Supabase configuration বা SDK পাওয়া যায়নি।');return;}
    db=clientLib.createClient(cfg.url,cfg.publishableKey,{auth:{persistSession:true,autoRefreshToken:true,detectSessionInUrl:true}});
    const {data:{session}}=await db.auth.getSession();if(session){try{await enter(session.user);}catch(err){showMessage('loginMessage',err.message);}}
    db.auth.onAuthStateChange(async(event,session)=>{
      if(event==='PASSWORD_RECOVERY'){showRecoveryMode();}
      if(event==='SIGNED_OUT'){loginShell.hidden=false;appShell.hidden=true;}
    });
    if(new URLSearchParams(location.hash.replace(/^#/, '')).get('type')==='recovery'){
      showRecoveryMode();
    }
  }

  // Password recovery UI is created here so admin.html does not need structural edits.
  const recoveryBox = document.createElement('section');
  recoveryBox.id = 'passwordRecoveryBox';
  recoveryBox.hidden = true;
  recoveryBox.style.cssText = 'max-width:420px;margin:24px auto;padding:22px;border:1px solid #d9e2ec;border-radius:14px;background:#fff;color:#102a43;';
  recoveryBox.innerHTML = `
    <h2 style="margin-top:0">নতুন পাসওয়ার্ড সেট করুন</h2>
    <p>কমপক্ষে ৮ অক্ষরের নতুন পাসওয়ার্ড দিন।</p>
    <form id="newPasswordForm">
      <label style="display:block;margin:12px 0">নতুন পাসওয়ার্ড
        <input id="newPassword" type="password" minlength="8" autocomplete="new-password" required style="display:block;width:100%;box-sizing:border-box;padding:11px;margin-top:6px">
      </label>
      <label style="display:block;margin:12px 0">পাসওয়ার্ড আবার লিখুন
        <input id="confirmNewPassword" type="password" minlength="8" autocomplete="new-password" required style="display:block;width:100%;box-sizing:border-box;padding:11px;margin-top:6px">
      </label>
      <button class="primary full" id="saveNewPasswordBtn" type="submit">নতুন পাসওয়ার্ড সংরক্ষণ করুন</button>
      <p class="message" id="recoveryMessage" role="status"></p>
    </form>`;
  loginShell.appendChild(recoveryBox);

  const forgotLink = document.createElement('button');
  forgotLink.type = 'button';
  forgotLink.textContent = 'পাসওয়ার্ড ভুলে গেছেন?';
  forgotLink.style.cssText = 'display:block;margin:10px auto;background:none;border:0;color:#1769aa;text-decoration:underline;cursor:pointer;font:inherit;';
  $('loginMessage').insertAdjacentElement('afterend', forgotLink);

  function showRecoveryMode() {
    loginShell.hidden = false;
    appShell.hidden = true;
    $('loginForm').hidden = true;
    forgotLink.hidden = true;
    recoveryBox.hidden = false;
    showMessage('recoveryMessage', 'নতুন পাসওয়ার্ড সেট করুন।', true);
  }

  forgotLink.addEventListener('click', async () => {
    const email = $('email').value.trim();
    if (!email) {
      showMessage('loginMessage', 'প্রথমে আপনার Admin Gmail লিখুন, তারপর Forgot Password চাপুন।');
      $('email').focus();
      return;
    }
    forgotLink.disabled = true;
    showMessage('loginMessage', 'Password reset email পাঠানো হচ্ছে…', true);
    const redirectTo = `${location.origin}${location.pathname}`;
    const { error } = await db.auth.resetPasswordForEmail(email, { redirectTo });
    forgotLink.disabled = false;
    if (error) {
      showMessage('loginMessage', 'Reset email পাঠানো যায়নি: ' + error.message);
      return;
    }
    showMessage('loginMessage', 'Reset link আপনার Gmail-এ পাঠানো হয়েছে। Inbox এবং Spam folder দেখুন।', true);
  });

  $('newPasswordForm').addEventListener('submit', async e => {
    e.preventDefault();
    const password = $('newPassword').value;
    const confirm = $('confirmNewPassword').value;
    if (password.length < 8) {
      showMessage('recoveryMessage', 'পাসওয়ার্ড কমপক্ষে ৮ অক্ষরের হতে হবে।');
      return;
    }
    if (password !== confirm) {
      showMessage('recoveryMessage', 'দুটি পাসওয়ার্ড মিলছে না।');
      return;
    }
    $('saveNewPasswordBtn').disabled = true;
    showMessage('recoveryMessage', 'পাসওয়ার্ড আপডেট হচ্ছে…', true);
    const { error } = await db.auth.updateUser({ password });
    $('saveNewPasswordBtn').disabled = false;
    if (error) {
      showMessage('recoveryMessage', 'পাসওয়ার্ড আপডেট হয়নি: ' + error.message);
      return;
    }
    await db.auth.signOut();
    recoveryBox.hidden = true;
    $('loginForm').hidden = false;
    forgotLink.hidden = false;
    $('newPasswordForm').reset();
    showMessage('loginMessage', 'নতুন পাসওয়ার্ড সেট হয়েছে। এখন Admin Email ও নতুন Password দিয়ে Login করুন।', true);
    history.replaceState(null, document.title, location.pathname + location.search);
  });

  $('loginForm').addEventListener('submit',async e=>{e.preventDefault();$('loginBtn').disabled=true;showMessage('loginMessage','যাচাই করা হচ্ছে…',true);const {data,error}=await db.auth.signInWithPassword({email:$('email').value.trim(),password:$('password').value});$('loginBtn').disabled=false;if(error){showMessage('loginMessage','লগইন হয়নি: '+error.message);return;}try{await enter(data.user);}catch(err){showMessage('loginMessage',err.message);}});
  $('logoutBtn').addEventListener('click',logout);
  document.querySelectorAll('.nav-item').forEach(b=>b.addEventListener('click',()=>showView(b.dataset.view)));
  document.querySelectorAll('[data-goto]').forEach(b=>b.addEventListener('click',()=>showView(b.dataset.goto)));
  $('newProductBtn').addEventListener('click',()=>openProduct());
  $('newCategoryBtn').addEventListener('click',()=>openCategory(null));
  $('categoryForm').addEventListener('submit',saveCategory);
  $('categorySearch').addEventListener('input',renderCategories);$('newStoreBtn').addEventListener('click',()=>{$('storeForm').reset();$('sActive').checked=true;showMessage('storeMessage','',true);openModal('storeModal');});
  $('productForm').addEventListener('submit',saveProduct);$('storeForm').addEventListener('submit',saveStore);$('productSearch').addEventListener('input',renderProducts);
  $('downloadCsvTemplateBtn').addEventListener('click',downloadCsvTemplate);
  if ($('csvFileInput')) $('csvFileInput').addEventListener('change',e=>handleCsvFile(e.target.files?.[0]));
if ($('importCsvBtn')) $('importCsvBtn').addEventListener('click',importCsv);
if ($('clearCsvBtn')) $('clearCsvBtn').addEventListener('click',clearCsv);
  document.querySelectorAll('[data-close]').forEach(b=>b.addEventListener('click',()=>closeModal(b.dataset.close)));
  document.querySelectorAll('.modal-backdrop').forEach(m=>m.addEventListener('click',e=>{if(e.target===m)closeModal(m.id);}));
  boot().catch(err=>showMessage('loginMessage','প্রাথমিক সেটআপে সমস্যা: '+err.message));
})();
