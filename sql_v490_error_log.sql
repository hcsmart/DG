-- v490: 에러로그 화면에 오류가 한 건도 쌓이지 않던 문제
-- 원인: error_log 표에 지우기 규칙만 있고 넣기·읽기 규칙이 없어, 화면이 보낸 오류 기록이 모두 거절됨
drop policy if exists error_log_ins on public.error_log;
create policy error_log_ins on public.error_log for insert to authenticated
  with check ((select public.mes_is_iptk_user()));
drop policy if exists error_log_sel on public.error_log;
create policy error_log_sel on public.error_log for select to authenticated
  using ((select public.mes_is_iptk_user()));
