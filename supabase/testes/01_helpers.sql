create or replace function public.teste(
  descricao text, usuario uuid, comando text,
  esperado_erro text default null, esperado_linhas int default null)
returns void language plpgsql as $$
declare n int;
begin
  perform set_config('request.jwt.claim.sub', coalesce(usuario::text, ''), true);
  execute 'set local role authenticated';
  begin
    execute comando;
    get diagnostics n = row_count;
    if esperado_erro is not null then
      raise notice 'FALHA (esperava erro "%") %', esperado_erro, descricao;
    elsif esperado_linhas is not null and n <> esperado_linhas then
      raise notice 'FALHA (linhas=%, esperado=%) %', n, esperado_linhas, descricao;
    else
      raise notice 'PASS %', descricao;
    end if;
  exception when others then
    if esperado_erro is not null and sqlerrm ilike '%' || esperado_erro || '%' then
      raise notice 'PASS (erro esperado) %', descricao;
    else
      raise notice 'FALHA % -> %', descricao, sqlerrm;
    end if;
  end;
  execute 'reset role';
end $$;
