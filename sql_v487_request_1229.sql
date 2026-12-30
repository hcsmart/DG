-- v487: 요청사항(2026-12-29) — 부품관리 칸 추가 · 설계 업무별 완료와 진척 비율 · 수주진척현황에서 검사·T/O·납품 등록
-- 기존 자료는 바꾸지 않고 칸·표를 더하고, job_progress_view 의 계산만 고친다. 여러 번 실행해도 된다.

-- 1) 부품관리: 분류명 · P/L 표기명 (분류 = part_group, 품번 = part_code, 명칭 = part_name)
alter table public.parts add column if not exists part_group_name text;
alter table public.parts add column if not exists pl_name text;

-- 2) 설계실적: 업무별 완료 표시
alter table public.design_results add column if not exists work_done boolean not null default false;
alter table public.design_results add column if not exists work_done_date date;

-- 3) 설계 업무별 진척 비율 (합계 100) — 설계실적등록 [⚙ 비율]에서 고친다
create table if not exists public.design_stage_rates(
  stage_name text primary key,
  rate_pct   integer not null check (rate_pct between 0 and 100),
  sort_order integer not null default 0
);
alter table public.design_stage_rates enable row level security;
drop policy if exists auth_all on public.design_stage_rates;
create policy auth_all on public.design_stage_rates for all
  using ((select public.mes_is_iptk_user())) with check ((select public.mes_is_iptk_user()));
grant select,insert,update,delete on public.design_stage_rates to authenticated;
insert into public.design_stage_rates(stage_name,rate_pct,sort_order)
  select * from (values ('레이아웃',34,1),('조립도',33,2),('부품도',33,3)) v(a,b,c)
   where not exists (select 1 from public.design_stage_rates);

-- 4) 진척 요약: 설계 %(업무별 완료 × 비율), 검사실적이 있으면 검사 「진행」, 안내 문구
do $do$
declare d text := pg_get_viewdef('public.job_progress_view'::regclass, true); r text[]; b text;
begin
  if position('dsg_pct' in d) > 0 then return; end if;   -- 이미 적용됨
  foreach r slice 1 in array array[
    ['COALESCE(design_results.work_type, ''설계''::text) <> ''조립''::text', 'COALESCE(design_results.work_type, ''설계''::text) = ''설계''::text'],
    ['COALESCE(st.rcv, 0::bigint) AS set_rcv',
     'COALESCE(st.rcv, 0::bigint) AS set_rcv, COALESCE(dw.pct, 0) AS dsg_pct, COALESCE(iw.cnt, 0::bigint) AS insp_work'],
    ['LEFT JOIN st ON st.job_no = so.job_no',
     'LEFT JOIN st ON st.job_no = so.job_no
      LEFT JOIN (SELECT x.job_no, LEAST(100, sum(x.rate_pct))::integer AS pct
                   FROM (SELECT DISTINCT q.job_no, s.stage_name, s.rate_pct
                           FROM public.design_results q
                           JOIN public.design_stage_rates s
                             ON position(replace(s.stage_name, '' '', '''') in replace(COALESCE(q.remark, ''''), '' '', '''')) > 0
                          WHERE q.work_done AND COALESCE(q.work_type, ''설계'') = ''설계'') x
                  GROUP BY x.job_no) dw ON dw.job_no = so.job_no
      LEFT JOIN (SELECT q.job_no, count(*) AS cnt FROM public.design_results q WHERE q.work_type = ''검사'' GROUP BY q.job_no) iw ON iw.job_no = so.job_no'],
    ['b.set_rcv,', 'b.set_rcv, b.dsg_pct, b.insp_work,'],
    ['WHEN b.dsg_done THEN', 'WHEN b.dsg_done OR b.dsg_pct >= 100 THEN'],
    ['WHEN b.insp_cnt = 0 THEN ''wait''::text', 'WHEN b.insp_cnt = 0 AND b.insp_work > 0 THEN ''run''::text WHEN b.insp_cnt = 0 THEN ''wait''::text'],
    [') * 10 AS progress_pct', ') * 10 + CASE WHEN st_design = ''run''::text AND NOT design_outsourced THEN LEAST(dsg_pct, 99) / 10 ELSE 0 END AS progress_pct'],
    ['WHEN dsg_steps = 0 THEN ''설계계획을 등록해 세부공정을 만드세요.''::text',
     'WHEN dsg_results = 0 THEN ''설계실적을 등록하세요.''::text WHEN dsg_steps = 0 THEN (''설계실적등록에서 끝난 업무의 [완료]를 체크하세요. (설계 ''::text || dsg_pct::text) || ''%)''::text'],
    ['''검사실적을 등록하세요.''::text', '''검사 판정을 등록하세요. (수주진척현황의 검사 칸)''::text'],
    ['''T/O 후 수주등록에 T/O 완료일을 입력하세요.''::text', '''T/O 후 완료일을 등록하세요. (수주진척현황의 T/O 칸)''::text'],
    ['''납품 후 수주등록에 납품 완료일을 입력하세요.''::text', '''납품 후 납품일을 등록하세요. (수주진척현황의 납품 칸)''::text']
  ] loop
    b := replace(d, r[1], r[2]);
    if b = d then raise exception '바꿀 곳을 찾지 못함: %', r[1]; end if;
    d := b;
  end loop;
  b := regexp_replace(d, 'AS delivery_days_left(\s+FROM graded g)', 'AS delivery_days_left, dsg_pct, insp_work\1');
  if b = d then raise exception '끝 칸을 찾지 못함'; end if;
  execute 'create or replace view public.job_progress_view as ' || b;
end $do$;
notify pgrst, 'reload schema';
