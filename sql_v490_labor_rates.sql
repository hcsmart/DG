-- v490 : 작업단가 기본 목록 — 기준정보 › 단가관리 › 작업단가 화면에 나오는 단가를 한 번에 넣는다.
--   이미 있는 단가코드는 건드리지 않습니다 (금액을 고쳐 둔 것도 그대로). 없는 코드만 30,000원/h 로 들어갑니다.
--   넣은 뒤 실제 단가는 작업단가 화면에서 고치세요.
-- Supabase SQL Editor 에서 실행하세요. 두 번 실행해도 안전합니다.

insert into public.labor_rates (rate_code, rate_name, rate_type, rate_per_hour) values
  ('MF' ,'MF(연삭)'    ,'가공',30000),
  ('LS' ,'LS(선반)'    ,'가공',30000),
  ('MS' ,'MS(밀링小)'  ,'가공',30000),
  ('ML' ,'ML(밀링大)'  ,'가공',30000),
  ('RD' ,'RD(레디얼)'  ,'가공',30000),
  ('MCT','MCT'         ,'가공',30000),
  ('GL' ,'GL(평면연마)','가공',30000),
  ('GS' ,'GS(성형연마)','가공',30000),
  ('JIG','JIG/방전탭'  ,'가공',30000),
  ('WC' ,'WC(와이어)'  ,'가공',30000),
  ('WD' ,'WD(방전)'    ,'가공',30000),
  ('MCH','가공 공통'   ,'가공',30000),
  ('ASM','조립 공통'   ,'조립',30000),
  ('TO' ,'T/O 공통'    ,'T/O' ,30000),
  ('INS','검사 공통'   ,'검사',30000),
  ('DSN','설계 공통'   ,'설계',30000)
on conflict (rate_code) do nothing;

-- 확인
select rate_code, rate_name, rate_type, rate_per_hour
  from public.labor_rates
 order by rate_type, rate_code;
