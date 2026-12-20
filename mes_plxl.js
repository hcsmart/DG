/* mes_plxl.js — 동구기업 PART LIST 엑셀 양식(원재료PL · 구매품PL)을 PartList 화면의 표준 열로 바꾼다 (v429)
 *  원재료 양식 : 제번 / 순번 · 품번 · 재질 · 수량 · 완성치수(두께·가로·세로 3칸) · 첨부 · 비고
 *  구매품 양식 : 제번 / 순번 · 품번 · Type · 수량 · 규격 · 첨부(제조사 또는 "도면") · 비고
 *  → 원재료 : 금형번호 · 품명 · 재질 · 형태(사각, Φ 가 있으면 환봉) · 규격(두께*가로*세로) · 두께 · 수량 · 비고
 *  → 구매품 : 금형번호 · 품명 · 형식 · 규격 · 수량 · MAKER · 비고   ("도면" 은 비고 「도면 참조」)
 *  이 양식이 아니면 null 을 돌려준다 (화면의 기존 읽기 방식 그대로). */
(function(){
 const T=v=>String(v??'').replace(/[\t\r\n]+/g,' ').replace(/\s{2,}/g,' ').trim();
 const at=(r,re)=>r.findIndex(c=>re.test(T(c)));
 function head(grid){
  for(let i=0;i<Math.min(grid.length,25);i++){
   const r=grid[i]||[],pn=at(r,/^품\s*번$/),qty=at(r,/^수\s*량$/);
   if(pn<0||qty<0||at(r,/^품\s*명$/)>=0)continue;
   const att=at(r,/^첨\s*부$/),rem=at(r,/^비\s*고$/);
   const mat=at(r,/^재\s*질$/),dim=at(r,/^완\s*성\s*치\s*수$/);
   if(mat>=0&&dim>=0)return {i,kind:'mat',pn,qty,att,rem,mat,dim};
   const type=at(r,/^type$/i),spec=at(r,/^규\s*격$/);
   if(type>=0&&spec>=0&&att>=0)return {i,kind:'pur',pn,qty,att,rem,type,spec};
  }
  return null;
 }
 /* 양식 위쪽 「제번」 칸 오른쪽 값. C26086A-A002 처럼 뒤에 붙은 표기는 떼고 제번(C26086A)만 쓴다 */
 function job(grid){
  for(let i=0;i<Math.min(grid.length,12);i++){const r=grid[i]||[];
   for(let j=0;j<r.length;j++)if(/^(관\s*리\s*)?제\s*번$/.test(T(r[j]))){
    for(let k=j+1;k<r.length;k++){const v=T(r[k]).replace(/\s+/g,'').toUpperCase();
     if(v){const m=v.match(/^([A-Z]\d{5}[A-Z])(?=[-_]|$)/);return m?m[1]:v}}}}
  return '';
 }
 function norm(grid){
  const h=head(grid);if(!h)return null;
  const rows=[],g=(r,c)=>c<0?'':T(r[c]);
  for(let i=h.i+1;i<grid.length;i++){
   const r=grid[i]||[],pn=g(r,h.pn);if(!pn)continue;
   const att=g(r,h.att),rem=g(r,h.rem);
   if(h.kind==='mat'){
    const d=[g(r,h.dim),g(r,h.dim+1),g(r,h.dim+2)];
    const sp=d.filter(Boolean).join('*');
    rows.push([pn,'',g(r,h.mat),/[Øø\u00d8φΦ]/.test(sp)?'환봉':'사각',sp,d[0],g(r,h.qty),[rem,att].filter(Boolean).join(' ')]);
   }else{
    const sp=g(r,h.spec),dw=/^도\s*면$/.test(att);
    let mk=dw?'':att;if(!mk){const m=sp.match(/\(([A-Za-z가-힣][A-Za-z가-힣 .&-]*)\)\s*$/);if(m)mk=m[1].trim()}
    rows.push([pn,'',g(r,h.type),sp,g(r,h.qty),mk,[rem,dw?'도면 참조':''].filter(Boolean).join(' ')]);
   }
  }
  return {kind:h.kind,job:job(grid),rows:rows.length,
   grid:[h.kind==='mat'?['금형번호','품명','재질','형태','규격','두께','수량','비고']:['금형번호','품명','형식','규격','수량','MAKER','비고'],...rows]};
 }
 /* 양식에 제번이 비어 있을 때 — 파일 이름에 제번(C26172A)이 온전히 있으면 그것을 쓰고, 앞부분(C26086)만 있으면 확인용으로만 쓴다 */
 const UP=n=>String(n||'').toUpperCase();
 function jobOfName(n){const m=UP(n).match(/(?:^|[^A-Z0-9])([A-Z]\d{5}[A-Z])(?![A-Z0-9])/);return m?m[1]:''}
 function baseOfName(n){const m=UP(n).match(/(?:^|[^A-Z0-9])([A-Z]\d{5})/);return m?m[1]:''}
 let libP=null;
 const lib=()=>window.XLSX?Promise.resolve():(libP=libP||new Promise((ok,ng)=>{const s=document.createElement('script');
  s.src='https://cdn.jsdelivr.net/npm/xlsx@0.18.5/dist/xlsx.full.min.js';s.onload=()=>ok();
  s.onerror=()=>{libP=null;ng(new Error('엑셀 읽기 모듈을 불러오지 못했습니다 (인터넷 연결 확인)'))};document.head.appendChild(s)}));
 /* 엑셀파일 → 이 양식인 첫 시트. 아니면 null */
 async function read(file){
  await lib();
  const wb=XLSX.read(await file.arrayBuffer(),{type:'array'});
  for(const n of wb.SheetNames){
   const grid=XLSX.utils.sheet_to_json(wb.Sheets[n],{header:1,raw:false,defval:'',blankrows:false});
   const r=norm(grid);if(r){if(!r.job)r.job=jobOfName(file.name);return {...r,sheet:n,nameBase:baseOfName(file.name)}}
  }
  return null;
 }
 const tsv=g=>g.map(r=>r.map(c=>T(c)).join('\t')).join('\n');
 window.MESPLXL={norm,read,job,tsv,jobOfName,baseOfName};
})();
