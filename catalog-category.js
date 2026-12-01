/* Shared KINI007 category resolver. Keep category_id as the canonical product link. */
(() => {
  "use strict";
  const normalize = value => String(value ?? "").trim().toLowerCase()
    .normalize("NFKD").replace(/[\u0300-\u036f]/g, "")
    .replace(/&/g, " and ").replace(/[^a-z0-9]+/g, "-").replace(/^-|-$/g, "");
  const aliases = {
    electronics:["electronics","electronic","tech","technology","mobile","mobiles","smartphone","smartphones"],
    fashion:["fashion","clothing","apparel"],
    "home-living":["home","home-living","household"],
    "beauty-personal-care":["beauty","personal-care","cosmetics"],
    "health-wellness":["health","fitness","wellness"],
    "sports-outdoors":["sports","sport","outdoors"],
    "books-education":["books","book","study","education"],
    automotive:["automotive","automobile","car","cars","motorcycle"],
    "jewelry-watches":["jewelry","jewellery","diamond","watch","watches"],
    "groceries-household":["grocery","groceries","household"],
    gaming:["gaming","games"]
  };
  function path(item, rows) {
    const names=[item.name]; let parent=item.parent_id, guard=0;
    while(parent!=null && guard++<8) {
      const p=rows.find(x=>String(x.id)===String(parent)); if(!p) break;
      names.unshift(p.name); parent=p.parent_id;
    }
    return names.join(" › ");
  }
  function rootOf(item, rows) {
    let current=item, guard=0;
    while(current?.parent_id!=null && guard++<8) {
      const parent=rows.find(x=>String(x.id)===String(current.parent_id)); if(!parent) break;
      current=parent;
    }
    return current || item;
  }
  function resolve(input, rows) {
    if(!input || !Array.isArray(rows) || !rows.length) return null;
    if(input.category_id!=null && input.category_id!=="") {
      const byId=rows.find(x=>String(x.id)===String(input.category_id));
      if(byId) return byId;
    }
    const categoryValue=normalize(input.category_slug || input.category);
    const subValue=normalize(input.subcategory_slug || input.subcategory);
    const bySlug=value=>rows.find(x=>normalize(x.slug)===value || normalize(x.name)===value);
    const rootAliases=Object.entries(aliases).find(([,values])=>values.some(v=>normalize(v)===categoryValue))?.[0];
    let root=bySlug(categoryValue) || (rootAliases ? rows.find(x=>x.slug===rootAliases && x.parent_id==null) : null);
    let sub=bySlug(subValue);
    if(sub) {
      const subRoot=rootOf(sub,rows);
      if(!root || String(subRoot.id)===String(root.id)) return sub;
    }
    if(root) return root;
    if(!categoryValue && sub) return sub;
    return null;
  }
  function legacyFields(item, rows) {
    const root=rootOf(item,rows);
    return {category:root.slug, subcategory:String(item.id)===String(root.id)?null:item.slug, category_id:item.id};
  }
  window.KINI007CatalogMapping={normalize,path,rootOf,resolve,legacyFields};
})();
