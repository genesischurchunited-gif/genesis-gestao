-- Desativa a RC de mutirões, preservando a Agenda, as inscrições e o histórico.
revoke execute on function public.zeladoria_mutirao_gestao(uuid),public.zeladoria_mutirao_pessoal(uuid),
  public.zeladoria_mutirao_salvar(uuid,uuid,uuid,text,timestamp,timestamp,uuid[],boolean),
  public.zeladoria_mutirao_inscrever(uuid,uuid),public.zeladoria_mutirao_presenca(uuid,uuid,uuid,uuid,boolean)
  from authenticated;
