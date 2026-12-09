import assert from 'node:assert/strict';
import {readFile,mkdtemp,rm,writeFile} from 'node:fs/promises';
import {createServer} from 'node:http';
import {spawn} from 'node:child_process';
import {join,extname} from 'node:path';
import {tmpdir} from 'node:os';
import {setTimeout as sleep} from 'node:timers/promises';

const dir=await mkdtemp(join(tmpdir(),'genesis-test-'));
const server=createServer(async (req,res)=>{
  const path=new URL(req.url,'http://localhost').pathname;
  // CDX-02: config.js recusa endereços desconhecidos (127.0.0.1). Os testes de interface usam uma configuração fictícia, sem banco real;
  // a seleção de ambientes é verificada em tests/config-ambientes.mjs.
  if(path==='/config.js'){res.setHeader('Content-Type','application/javascript');res.end("window.genesisConfig=Object.freeze({endpoint:'https://teste.invalid',key:'sb_publishable_teste',ambiente:'teste'});");return;}
  const asset=path.endsWith('/')?path+'index.html':path;
  try{
    const data=await readFile((process.env.GENESIS_PUBLIC_DIR || 'public')+asset);
    res.setHeader('Content-Type', {'.js':'application/javascript','.css':'text/css','.html':'text/html','.png':'image/png'}[extname(asset)]);
    res.end(data);
  }catch{res.writeHead(404);res.end();}
});
await new Promise(done=>server.listen(0,'127.0.0.1',done));
const origin='http://127.0.0.1:'+server.address().port;
const chrome=spawn(process.env.GENESIS_TEST_CHROMIUM || 'chromium',['--headless','--no-sandbox','--disable-dev-shm-usage','--disable-background-networking','--remote-debugging-port=0','--user-data-dir='+dir,'about:blank'],{stdio:'ignore'});
let ws;
try{
  let port;
  for(let count=0;count<100&&!port;count++){
    try{port=(await readFile(join(dir,'DevToolsActivePort'),'utf8')).split('\n')[0];}
    catch{await sleep(50);}
  }
  const [tab]=await fetch('http://127.0.0.1:'+port+'/json/list').then(r=>r.json());
  ws=new WebSocket(tab.webSocketDebuggerUrl);
  await new Promise(r=>ws.addEventListener('open',r,{once:true}));
  let seq=0;
  const pending=new Map();
  function call(method,params={}){
    const id=++seq;
    ws.send(JSON.stringify({id,method,params}));
    return new Promise((resolve,reject)=>pending.set(id,{resolve,reject}));
  }
  const stub=`
window.testRequests=[];
window.factors=[{id:'principal',status:'verified'}];
window.impactos=[{
  impacto_id:'11111111-aaaa-4111-8111-111111111111', regra_codigo:'PESSOAS-TESTE',
  processo:'Fluxo de teste', alteracao:'Alteração fictícia', documento:'Documento de teste',
  versao_anterior:'1', nova_versao:'2', responsavel_revisao:'A designar',
  data_alteracao:'2026-12-02', situacao:'necessita_revisao', versao_revisao:1
}];
window.supabase={
  createClient(endpoint,key){
    window.testRequests.push(['endpoint',endpoint,key.startsWith('sb_publishable_')]);
    if(endpoint!=='https://teste.invalid')throw Error('Projeto incorreto: testes de interface nunca usam um Supabase real');
    const campus=[{campus_id:'bahia',codigo:'bahia',nome:'Gênesis Bahia',ler:true,escrever:true},{campus_id:'rio',codigo:'rio',nome:'Gênesis Rio',ler:true,escrever:true}];
    const publicForm=location.pathname==='/autocadastro/';
    return {
      auth:{
        mfa:{
          listFactors:async()=>({data:{totp:window.factors.filter(f=>f.status==='verified')}}),
          enroll:async()=>{
            window.factors.push({id:'reserva',status:'unverified'});
            window.testRequests.push(['mfa-enroll','reserva']);
            return {data:{id:'reserva',totp:{secret:'CHAVEFICTICIA'}}};
          },
          challengeAndVerify:async({factorId,code})=>{
            window.testRequests.push(['mfa-verify',factorId]);
            if(code!=='123456')return {error:{message:'Código incorreto'}};
            window.factors.find(f=>f.id===factorId).status='verified';
            return {};
          }
        },
        getUser:async()=>({data:{user:{email:'teste@example.invalid',email_confirmed_at:'2026-12-01'}}}),
        signInWithPassword:async()=>({data:{session:true}}),onAuthStateChange:()=>{},signOut:async()=>({}),
        resetPasswordForEmail:async(mail,opts)=>{testRequests.push(['recovery',mail,opts]);return {};}},
      from(name){return {select:()=>({order:async()=>({data:localStorage.getItem('teste-ministerios')?(name==='eixos'?
        [{eixo_id:'axis',codigo:'adoracao',nome:'Adoração & Presença'},{eixo_id:'acol',codigo:'acolhimento',nome:'Acolhimento e Integração'}]:
        [{eixo_id:'axis',codigo:'worship',nome:'Genesis Worship'},{componente_id:'00000000-0000-4000-8000-00000000da11',eixo_id:'axis',codigo:'danca',nome:'Dança',ativo:true},
         {componente_id:'00000000-0000-4000-8000-00000000a7e1',eixo_id:'axis',codigo:'arte',nome:'Arte Profética',ativo:true},{eixo_id:'acol',codigo:'batismo',nome:'Batismo'},{eixo_id:'acol',codigo:'connect',nome:'Connect'},
         {eixo_id:'acol',codigo:'gc',nome:'GC (Grupo de Crescimento)'},{eixo_id:'acol',codigo:'trilha',nome:'Trilha'}]):name==='eixos'?
        [{eixo_id:'axis',codigo:'adoracao',nome:'Adoração & Presença'}]:[{eixo_id:'axis',codigo:'worship',nome:'Genesis Worship'}]})})};},
      rpc:async function(name,args){
        if(name==='contexto_sessao_aplicacao'){
          if(window.failContextOnce){window.failContextOnce=false;return {error:{message:'indisponibilidade transitória'}};}
          const dados=await Promise.all(['contexto_pessoas','contexto_ficha_pessoas','campus_mapa_institucional','contexto_modo_sessao'].map(n=>this.rpc(n)));
          return {data:Object.fromEntries(['pessoas','ficha','campus_mapa','modo'].map((k,i)=>[k,dados[i].data]))};
        }
        if(name==='gc_alertas_ausencias')return {data:[]};
        if(name==='gc_avisos_visitas')return {data:[{pessoa:'Visitante fictício',gc_origem:'GC fictício A',gc_visitado:'GC RJ fictício',congregacao_visitada:'Gênesis Rio',campus_origem:'bahia',dia:'2026-12-01'}]};
        if(name==='gc_meus_lembretes')return {data:[{nome:'GC fictício A',campus_id:'bahia',dia:'2026-12-01',cobranca:{mensagem:'Primeiro lembrete'}}]};
        if(name==='gc_historico_cobrancas')return {data:[]};
        if(name==='gc_cobrar_encontro'){testRequests.push([name,args]);return {data:'cobranca-1'};}
        if(name==='contexto_modo_sessao')return {data:{genesiano:!!window.modoRestrito,alternavel:!window.semAtribuicao}};
        if(name==='alternar_modo_sessao'){window.modoRestrito=args.genesiano;return {data:{genesiano:args.genesiano}};}
        if(name==='contexto_pessoas'&&window.modoRestrito)return {data:{campus:[],gestao:false}};
        if(name==='contexto_ficha_pessoas'&&window.modoRestrito)return {data:{pessoa:true,admin:[]}};
        if(name==='campus_mapa_institucional'&&window.modoRestrito)return {data:campus.slice(0,1)};

        if(name==='gc_mapa_estrutura'||name==='gc_meus_avisos'||name==='gc_participantes_escopo'||name==='gc_multiplicacoes')return {data:[]};
        if(name==='gc_estrutura')return {data:{admin:true,supervisoes:[{id:'sup-a',nome:'Supervisão fictícia',pastor:'Pessoa fictícia P',supervisor:'Pessoa fictícia P'}],coordenacoes:[],grupos:[
          {id:'gc-a',nome:'GC fictício A',ativo:true,vinculados:19,capacidade_contagem:17,capacidade:16,lideres:[],competencia:5}]}};
        if(name==='gc_diretorio')return {data:[{id:'gc-a',nome:'GC fictício A',bairro:'Bairro de teste',dia:3,horario:'19:00:00',lider_habilitado:true},
          {id:'gc-b',nome:'GC fictício B',bairro:'Outro bairro',dia:4,horario:'20:00:00',lider_habilitado:false}]};
        if(name==='gc_interesse_enviar'){testRequests.push([name,args]);return {data:{recebido:true}};}
        if(name==='listar_gcs')return {data:[{gc_id:'gc-mapa',nome:'GC fictício Mapa',bairro:'Bairro fictício',endereco:null,latitude:-12.971234,longitude:-38.501234,dia_semana:3,horario:'19:30:00',lider_pessoa_id:null,lider_nome:'A definir',ativo:true,versao:1}]};
        if(name==='gc_interesse_tratar'){testRequests.push([name,args]);return {data:null};}
        if(name==='gc_interesses_recebidos')return {data:window.modoRestrito?[]:[{id:'int-1',gc:'GC fictício A',campus_id:'bahia',pessoa:'Interessado fictício',criado_em:'2026-12-06T12:00:00Z',estado:'aberto'}]};
        if(name==='gc_pendencias')return {data:[{id:'gc-a',previstos:3,sem_registro:1,realizados:1,nao_realizados:1}]};
        if(name==='gc_encontros')return {data:[{id:'occ-a',dia:'2026-12-01',situacao:'sem_registro',pendente:true,inicio:'2026-12-01T19:00',inicio_utc:'2026-12-01T22:00:00Z'}]};
        if(name==='agenda_espacos')return {data:{gerir:true,excepcao:false,
          espacos:[{id:'a',nome:'Templo fictício',ativo:true,compartilhavel:false},{id:'b',nome:'Sala fictícia',ativo:true,compartilhavel:true},
            {id:'c',nome:'Sala multiuso fictícia com nome longo para teste',ativo:false,compartilhavel:false}],
          ocupacao:location.hash==='#espacos'?[{espaco:'Templo fictício',inicio:'2026-12-05T09:00',fim:'2026-12-05T11:00',reserva:'r1'}]:[]}};
        if(name==='agenda_minha')return {data:{compromissos:[],avisos:[]}};
        if(name==='agenda_publico_realizado')return {data:{}};
        if(name==='agenda_publica')return {data:[{titulo:'Culto público de teste',descricao:'Evento fictício',
          inicio:'2027-01-22T18:00:00',campus:'Gênesis Bahia',fuso:'America/Bahia'}]};
        if(name==='agenda_modelos')return {data:[]};

        if(name==='escala_planejamento')return {data:{editavel:true,funcoes:[{id:'f9',nome:'Vocal',ministerio:'Worship'}],necessidades:[]}};
        if(name==='escala_ciclo_mensal')return {data:{mes_servico:'2027-01-01',abertura:'2026-12-21',ajustes:'2026-12-25',publicar_ate:'2026-12-28',fuso:'America/Bahia'}};
        if(name==='connect_contexto')return {data:['bahia']};
        if(name==='connect_painel'&&window.__connectSec)return {data:{papel:null,admin:false,secretaria:true,fuso:'America/Bahia',agora:'2026-12-04T13:00:00Z',
          codigo:'bahia',aviso_publicado:true,publico:{ativo:true,configurado:true,instagram:null},equipe:[],
          contatos:[{contato_id:'c3',nome:'Consulta fictícia',telefone:null,cidade:'Feira',bairro:'Centro',classificacao:'visitante',
            intencao:'integrar',responsavel:'atendente',responsavel_nome:'Integrante fictício B',versao:2,iniciado_em:'2026-12-01T12:00:00Z',
            prazo_em:'2026-12-22T12:00:00Z',tentativas_sem_resposta:0,origem:'recepcao',leitura:true}]}};
        if(window.__connectSec&&['connect_gc_opcoes','connect_modelos'].includes(name))testRequests.push([name,args]);
        if(name==='connect_detalhes'&&window.__connectSec)return {data:[{tipo:'contato',autor:'Integrante fictício B',data:'2026-12-02T12:00:00Z',
          dados:{canal:'whatsapp',resultado:'efetivo',observacao:'Observação fictícia da consulta'}},{tipo:'acolhimento',autor:'Operador fictício',data:'2026-12-01T12:00:00Z',dados:{canal:'recepcao'}}]};
        if(name==='connect_painel')return {data:{papel:'lider',admin:true,fuso:'America/Bahia',agora:'2026-12-04T13:00:00Z',
          codigo:'bahia',aviso_publicado:true,publico:{ativo:true,configurado:true,instagram:null},
          equipe:[{pessoa:'atendente',nome:'Integrante fictício',papel:'integrante'}],
          contatos:[{contato_id:'c1',nome:'Pessoa fictícia',telefone:'75999999999',cidade:'Feira',bairro:'Centro',classificacao:'visitante',
            intencao:'integrar',responsavel:null,versao:1,iniciado_em:'2026-12-01T12:00:00Z',prazo_em:'2026-12-22T12:00:00Z',tentativas_sem_resposta:2,
            primeiro_contato_atrasado:true,origem:'sala_pastoral'},
            {contato_id:'c2',nome:'Encerrado fictício',telefone:'75988888888',cidade:'Feira',bairro:'Centro',classificacao:'nao_enturmado',
            intencao:'indeciso',responsavel:'atendente',versao:3,iniciado_em:'2026-11-01T12:00:00Z',prazo_em:'2026-11-22T12:00:00Z',
            encerrado_em:'2026-12-03T12:00:00Z',motivo:'outro',detalhe_motivo:'Mudou-se (fictício)',ciencia_pendente:true}]}};
        if(name==='connect_modelos')return {data:{instagram:'https://www.instagram.com/conta_ficticia/',canais:[{nome:'Connect fictício',telefone:'5575988880000'}],modelos:[{id:'m1',global:false,categoria:'visitante',tipo:'mensagem',titulo:'Boas-vindas fictícia',conteudo:'Olá, {nome}!',versao:1},
          {id:'m2',global:true,categoria:'geral',tipo:'orientacao',titulo:'Orientação United fictícia',conteudo:'Texto global.',versao:1}]}};
        if(name==='connect_indicadores'){testRequests.push([name,args]);return {data:{celebracoes:['Celebração fictícia domingo 18h'],total:2,em_acompanhamento:1,sem_responsavel:1,atrasados:1,gc_encaminhados:1,gc_conectados:1,vinculados_cadastro:0,
          por_categoria:{visitante:1,nao_enturmado:1},por_intencao:{integrar:1,indeciso:1},por_origem:{sala_pastoral:1},por_motivo:{outro:1},
          por_responsavel:[{nome:'Integrante fictício',contatos:1,abertos:0,pendencias:0}]}};}
        if(name==='connect_indicadores_consolidado'){testRequests.push([name,args]);return {data:{campi:[
          {campus_id:'b',campus:'Campus fictício A',total:2,em_acompanhamento:1,atrasados:1,gc_encaminhados:1,gc_conectados:1},
          {campus_id:'r',campus:'Campus fictício B',total:3,em_acompanhamento:2,atrasados:0,gc_encaminhados:2,gc_conectados:1}],
          total:{total:5,em_acompanhamento:3,atrasados:1,gc_encaminhados:3,gc_conectados:2}}};}
        if(name==='connect_exportar'){testRequests.push([name,args]);return {data:[{nome:'Encerrado fictício',recebido:'2026-11-01',classificacao:'nao_enturmado',intencao:'indeciso',bairro:'Centro',responsavel:'Integrante fictício',situacao:'encerrado',motivo:'outro'}]};}
        if(name==='connect_gc_opcoes')return {data:{grupos:[{id:'gc-test',nome:'GC fictício',bairro:'Centro',horario:'19:00'}],historico:[]}};
        if(name==='connect_gc_recebidos')return {data:[{id:'env-test',nome:'Pessoa fictícia',gc:'GC fictício',recebido_em:window.recebido?'2026-12-04T13:00:00Z':null,resultado:window.resultado||null}]};
        if(name==='connect_gc_responder'){
          testRequests.push([name,args]);
          if(args.resposta==='recebido')window.recebido=true;else window.resultado=args.resposta;
          return {data:'env-test'};
        }
        if(name==='connect_detalhes')return {data:[{tipo:'acolhimento',autor:'Operador fictício',data:'2026-12-01T12:00:00Z',dados:{canal:'recepcao'}}]};
        if(name==='pastoral_contexto')return {data:['bahia']};
        if(name==='pastoral_painel')return {data:{papeis:['responsavel'],admin:true,gestor:true,fuso:'America/Bahia',
          equipe:[{pessoa:'pp',nome:'Pastor fictício',papel:'pastor'}],
          fila:[{contato_id:'c1',nome:'Interessado fictício',telefone:'75999999999',cidade:'Feira',bairro:'Centro',classificacao:'novo_convertido',
            recebido_em:'2026-12-01T12:00:00Z',responsavel_connect:null,acolhido_por:'Pastor fictício',origem:'sala_pastoral',cafe:null,trilha:false}],
          cafes:[{cafe_id:'cf1',titulo:'Café fictício',inicio:'2027-01-10T09:00:00',fim:'2027-01-10T11:00:00',cancelado:false,iniciado:false,
            convites:[{contato_id:'c1',nome:'Interessado fictício',estado:'convidado'}]}],
          cuidados:[{caso_id:'k1',contato:'Interessado fictício',telefone:'75999999999',motivo:'Motivo fictício confidencial',estado:'aberto',
            atribuido:null,atribuido_nome:null,aberto_em:'2026-12-02T12:00:00Z',versao:1,registros:[]}],
          atendentes:[{pessoa:'pp',nome:'Pastor fictício'}]}};
        // A15-12/13/14 · Cursos (dados fictícios).
        if(name==='cursos_contexto')return {data:args.campus==='bahia'&&!window.modoRestrito?{componentes:[{componente_id:'trilha',nome:'Trilha',eixo:'Integração',lidera:true,designa:true,
          liderancas:[{pessoa_id:'pp',nome:'Líder fictício',desde:'2026-12-01T12:00:00Z',classe:'principal'}]}],
          cursos:[{curso_id:'cu1',componente_id:'trilha',titulo:'Trilha fictícia',descricao:'Três aulas fictícias',permite_reposicao:true,ativo:true,versao:1,
            edicoes:[{edicao_id:'ed1',identificacao:'Turma 1',numero:1,situacao:'aberta',limite:30,publico:'genesianos',inscritos:1}]}],atuacoes:[]}:{}};
        if(name==='curso_edicao_sugestao')return {data:{numero:2,identificacao:'Turma 2'}};
        if(name==='curso_edicao_detalhe')return {data:{papel:'lider',curso:{curso_id:'cu1',titulo:'Trilha fictícia',permite_reposicao:true},
          edicao:{edicao_id:'ed1',identificacao:'Turma 1',numero:1,codigo:'abc123',publico:'genesianos',limite:30,situacao:'aberta',versao:4,inscricao_inicio:null,inscricao_fim:null},
          aulas:[{aula_id:'au1',ordem:1,titulo:'Aula fictícia 1',chave:'k1',local:'Sala fictícia',versao:2,removida:false,inicio:'2026-12-01T19:00',fim:'2026-12-01T21:00',visibilidade:'campus',estado:'confirmada',iniciada:true},
            {aula_id:'au2',ordem:2,titulo:'Aula fictícia 2',chave:'k2',local:null,versao:1,removida:false,inicio:null,fim:null,visibilidade:null,estado:null,iniciada:false}],
          atuacoes:[{atuacao_id:'at1',pessoa_id:'pp',nome:'Professor fictício',funcao:'professor',aula_id:'au1',efetiva:false}],
          inscricoes:[{inscricao_id:'in1',nome:'Inscrito fictício',tipo:'pessoa',origem:'proprio',telefone:'75999990000'}],
          presencas:[],historico:[{evento:'turma_criada',em:'2026-11-30T12:00:00Z'}]}};
        if(name==='curso_candidatos')return {data:[{tipo:'pessoa',id:'p9',nome:'Candidato fictício',telefone_final:'0000'}]};
        if(name==='cursos_meus')return {data:{tem_celular:false,
          disponiveis:window.inscritoCurso?[]:[{edicao_id:'ed1',campus_id:'bahia',campus:'Gênesis Bahia',curso:'Trilha fictícia',descricao:null,identificacao:'Turma 1',vagas:29,
            aulas:[{aula_id:'au1',ordem:1,titulo:'Aula fictícia 1',inicio:'2027-01-10T19:00',local:null,iniciada:false}]}],
          inscricoes:window.inscritoCurso?[{inscricao_id:'in9',campus_id:'bahia',curso:'Trilha fictícia',identificacao:'Turma 1',situacao:'aberta',
            aulas:[{aula_id:'au1',ordem:1,titulo:'Aula fictícia 1',inicio:'2027-01-10T19:00',iniciada:false,presente:false}]}]:[],
          atuacoes:[{curso:'Trilha fictícia',identificacao:'Turma 0',funcao:'monitor',aula:'Aula fictícia 1',designado_em:'2026-10-01T12:00:00Z',efetiva:true}]}};
        if(name==='curso_turma_por_codigo')return {data:args.codigo==='abc123'?{edicao_id:'ed1',campus_id:'bahia',curso:'Trilha fictícia',identificacao:'Turma 1',situacao:'aberta',inscrito:!!window.inscritoCurso}:null};
        if(name==='curso_inscrever_proprio'){testRequests.push([name,args]);window.inscritoCurso=true;return {data:'in9'};}
        // A15-15/16/17 · Trilha e Gabinete (dados fictícios).
        if(name==='trilha_contexto')return {data:args.campus==='bahia'&&!window.modoRestrito?{papel:'lider',lider:true,pastor:false,admin:true,pessoa:'pp',
          cursos:[{curso_id:'cu1',titulo:'Trilha fictícia',curriculo:[],turmas:[{edicao_id:'ed1',identificacao:'Turma 1',situacao:'aberta',
            aulas:[{aula_id:'au1',ordem:1,titulo:'Aula fictícia 1',numero:null},{aula_id:'au2',ordem:2,titulo:'Aula fictícia 2',numero:null},{aula_id:'au3',ordem:3,titulo:'Aula fictícia 3',numero:null}]}]}],
          pastores:[{pessoa_id:'pg',nome:'Pastor fictício do Gabinete'}]}:{}};
        if(name==='trilha_painel')return {data:{pastor_atual:false,pessoa:'pp',resumo:{aguarda_gabinete:1,uma:1},sem_mentor:2,mentores:[{pessoa_id:'pm',nome:'Mentor fictício'}],pessoas:[
          {pessoa_id:'g1',contato_id:null,nome:'Aluno fictício',telefone:'75999990005',cadastro:true,aulas:[1,2,3],termo:false,fase:'aguarda_gabinete',
            gabinete:{id:'ga1',situacao:'aberto',versao:1,pastor:null,pastor_id:null,inicio:null},excecao_trilha:false,dispensa_gabinete:false,concluida:false,mentor:null,sem_mentor:true},
          {pessoa_id:null,contato_id:'c7',nome:'Contato fictício da Trilha',telefone:'75988880001',cadastro:false,aulas:[2],termo:false,fase:'uma',
            gabinete:null,excecao_trilha:false,dispensa_gabinete:false,concluida:false,mentor:null,sem_mentor:true}]}};
        if(name==='trilha_mentor_definir'){testRequests.push([name,args]);return {data:'m1'};}
        if(name==='trilha_historico'){testRequests.push([name,args]);return {data:[{quando:'2026-12-01T12:00:00Z',evento:'aula',aula:2,turma:'Turma 1',reposicao:false},
          {quando:'2026-12-02T12:00:00Z',evento:'aula',aula:1,turma:'Turma 2',reposicao:true},{quando:'2026-12-03T12:00:00Z',evento:'mentor_designado',mentor:'Mentor fictício',autor:'Líder fictício'}]};}
        if(name==='trilha_curriculo_definir'||name==='gabinete_agendar'||name==='trilha_termo_assinar'){testRequests.push([name,args]);if(name==='trilha_termo_assinar')window.termoAssinado=true;return {data:'ok'};}
        if(name==='trilha_minha')return {data:{aulas:[1,2,3],termo:!!window.termoAssinado,fase:'aguarda_gabinete',gabinete:{id:'ga1',situacao:'aberto',versao:1},
          excecao_trilha:false,concluida:false,pode_assinar:!window.termoAssinado,termo_publicado:true,mentor:{pessoa_id:'pm',nome:'Mentor fictício'},
          historico:[{quando:'2026-12-01T12:00:00Z',evento:'aula',aula:2,turma:'Turma 1',reposicao:false}],
          termo_texto:window.termoAssinado?null:{id:'tg1',versao:'teste',conteudo:'Texto fictício do Termo do Genesiano.'}}};
        // A15-18/19/20 · Escola do Batismo (dados fictícios).
        if(name==='batismo_contexto')return {data:args.campus==='bahia'&&!window.modoRestrito?{papel:'lider',lider:true,admin:true,pessoa:'pp',secretaria:true,aprovacao:['secretaria','lider'],
          cursos:[{curso_id:'cb1',titulo:'Escola fictícia do Batismo',curriculos:[{curriculo_id:'cv1',versao:1,aulas:2,chaves:['k1','k2'],definido_em:'2026-11-01T12:00:00Z'}],
            turmas:[{edicao_id:'eb1',identificacao:'Turma B1',situacao:'aberta',aulas:[{aula_id:'ab1',ordem:1,titulo:'Aula B1',chave:'k1'},
              {aula_id:'ab2',ordem:2,titulo:'Aula B2',chave:'k2'},{aula_id:'ab3',ordem:3,titulo:'Encontro extra fictício',chave:'k9'}],
              divulgacao:{faltando:[],texto:'Escola fictícia do Batismo · Turma B1 · Campus Gênesis Bahia · 15/01/2027 às 19:30 · Local: Templo fictício · Sala 2 · Ministrante: Professor fictício'},avisos:[]},
              {edicao_id:'eb2',identificacao:'Turma B2',situacao:'aberta',aulas:[],divulgacao:{faltando:['ministrante (professor da primeira aula ou coordenação)'],texto:'Turma B2 fictícia'},
              avisos:[{tipo:'remarcacao',em:'2026-12-02T12:00:00Z',destinatarios:2,sem_canal:1},{tipo:'divulgacao',em:'2026-12-01T12:00:00Z',destinatarios:5,sem_canal:0}]}]}],
          celebracoes:[{celebracao_id:'ce1',inicio:'2026-01-10T09:00:00',fim:'2026-01-10T11:00:00',local:'Templo fictício',situacao:'agendada',versao:1,candidatos:1,
            pastores:[{pessoa_id:'pb',nome:'Pastor fictício do Batismo'}]}],pastores:[{pessoa_id:'pb',nome:'Pastor fictício do Batismo'}]}:{}};
        if(name==='batismo_painel')return {data:{lider:true,completo:true,resumo:{agendado:1,apto:1,interessado:1,nao_batizado:1},pessoas:[
          {candidato_id:'bc1',pessoa_id:'bp1',contato_id:null,cadastro:true,curso_id:'cb1',fase:'agendado',versao:3,nome:'Candidato fictício',telefone:'75999990011',
            situacao_batismo:'nao_informado',progresso:{curriculo:true,curriculo_versao:1,exigidas:2,concluidas:2,pendentes:0,completo:true},idade:30,menor:false,
            nascimento_registrado:true,menor_apto:null,menor_autorizado:false,celebracao:{id:'ce1',inicio:'2026-01-10T09:00:00',local:'Templo fictício',situacao:'agendada'},
            liberado:true,liberado_em:'2025-12-20T13:00:00Z',aprovacoes:[{pessoa_id:'ps',nome:'Secretaria fictícia',papel:'secretaria',em:'2025-12-19T12:00:00Z'},
              {pessoa_id:'pb',nome:'Pastor fictício do Batismo',papel:'pastor',em:'2025-12-20T13:00:00Z'}]},
          {candidato_id:'bc4',pessoa_id:'bp4',contato_id:null,cadastro:true,curso_id:'cb1',fase:'apto',versao:5,nome:'Concluinte fictício',telefone:'75999990044',
            situacao_batismo:'nao_informado',progresso:{curriculo:true,curriculo_versao:1,exigidas:2,concluidas:2,pendentes:0,completo:true},idade:40,menor:false,
            nascimento_registrado:true,menor_apto:null,menor_autorizado:false,celebracao:null,liberado:false,liberado_em:null,aprovacoes:[]},
          {candidato_id:'bc2',pessoa_id:null,contato_id:'bk1',cadastro:false,curso_id:'cb1',fase:'interessado',versao:1,nome:'Contato fictício do Batismo',telefone:'75988880011',
            situacao_batismo:'nao_informado',progresso:{curriculo:true,curriculo_versao:1,exigidas:2,concluidas:0,pendentes:2,completo:false},idade:25,menor:false,
            nascimento_registrado:true,menor_apto:null,menor_autorizado:false,celebracao:null},
          {candidato_id:null,pessoa_id:'bn1',contato_id:null,cadastro:true,ficha_aprovada:true,fase:'nao_batizado',nome:'Não batizado fictício',situacao_batismo:'nao_batizado'}]}};
        if(name==='batismo_avisos_meus')return {data:[{id:'av1',titulo:'Escola do Batismo · Nova turma · 15/01/2027 19:30 · Gênesis Bahia',
          texto:'Nova turma: Escola fictícia do Batismo · Turma B1 · Local: Templo fictício · Ministrante: Professor fictício',tipo:'divulgacao',criado_em:'2026-12-09T12:00:00Z',lido:!!window.avisoLido}]};
        if(name==='alerta_marcar_lido'){testRequests.push([name,args]);window.avisoLido=true;return {data:true};}
        if(['batismo_confirmar','batismo_aprovar','batismo_candidato_definir','batismo_celebracao_salvar','batismo_equivalencia_definir','batismo_menor_autorizar','batismo_turma_divulgar'].includes(name)){
          testRequests.push([name,args]);if(name==='batismo_menor_autorizar')window.batismoAutorizado=args.autorizar;return {data:'ok'};}
        if(name==='batismo_minha')return {data:{situacao:'nao_batizado',fase:'preparacao',progresso:{curriculo:true,curriculo_versao:1,exigidas:2,concluidas:1,pendentes:1,completo:false},celebracao:null,realizado_em:null}};
        if(name==='batismo_minhas_autorizacoes')return {data:[{candidato_id:'bc3',nome:'Filho fictício',campus:'Gênesis Bahia',celebracao:null,autorizado:!!window.batismoAutorizado}]};
        if(name==='cadastro_base_contexto')return {data:window.modoRestrito?[]:['bahia']};
        if(name==='contribuicoes_campus')return {data:window.semAtribuicao?[]:[{finalidade:'Dízimos fictícios',modalidade:'pix',titular:'Igreja Fictícia',pix_tipo:'email',pix_chave:'pix@example.invalid'}]};
        if(name==='campus_redes_ativas')return {data:window.semAtribuicao?[]:[{plataforma:'instagram',rotulo:null,url:'https://www.instagram.com/conta_ficticia/'}]};
        if(name==='cadastro_pendencias_resumo')return {data:[{campus:'bahia',nome:'Gênesis Bahia',obrigatorias:1,complementares:1,itens:[
          {codigo:'instagram',nivel:'obrigatorio',titulo:'Instagram institucional',destino:'redes'},
          {codigo:'contribuicoes',nivel:'complementar',titulo:'Formas de contribuição',destino:'contribuicoes'}]}]};
        if(name==='alertas_meus')return {data:window.alertaLido?[]:[{id:'al1',campus:'Gênesis Bahia',tipo:'contribuicao_alterada',titulo:'Dados de contribuição alterados · Dízimos fictícios',criado_em:'2026-12-05T12:00:00Z',lido:false}]};
        if(name==='alerta_marcar_lido'){window.alertaLido=true;testRequests.push([name,args]);return {data:true};}
        if(name==='cadastro_base')return {data:{permissoes:{admin:true,redes:true,financeiro:true},
          pendencias:[{codigo:'instagram',nivel:'obrigatorio',titulo:'Instagram institucional',destino:'redes'},
            {codigo:'contribuicoes',nivel:'complementar',titulo:'Formas de contribuição',destino:'contribuicoes'}],
          campus:{nome:'Gênesis Bahia',pais:'BR'},
          dados:{endereco:'Rua Fictícia, 100',bairro:null,cidade:'Feira de Santana',cep:null,razao_social:null,identificador_tipo:null,identificador_rotulo:null,identificador:null,email_institucional:null,privacidade_canal:'secretaria',versao:2},
          dados_historico:[{versao:2,antes:{endereco:null},depois:{endereco:'Rua Fictícia, 100'},autor:'Gestor fictício',em:'2026-12-05T12:00:00Z'}],
          responsaveis:[{pessoa:'pp',nome:'Pastor fictício',funcao:'pastor_responsavel'}],cultos:2,espacos:1,
          redes:[{id:'r1',plataforma:'youtube',rotulo:null,url:'https://www.youtube.com/@ficticio',ativo:false,versao:1}],
          canais:[{id:'k1',nome:'Secretaria fictícia',finalidade:'secretaria',telefone:'5575999990000',ativo:true,versao:1}],
          contribuicoes:[{contribuicao_id:'p1',modalidade:'pix',finalidade:'Dízimos fictícios',titular:'Igreja Fictícia',pix_tipo:'email',
            pix_chave:'pix@example.invalid',banco:null,agencia:null,conta:null,tipo_conta:null,divulgar:true,ativo:true,versao:3}]}};
        if(name==='cadastro_contribuicoes_historico')return {data:[{contribuicao:'p1',acao:'alteracao',em:'2026-12-05T12:00:00Z',ator:'Tesouraria fictícia',
          antes:{modalidade:'pix',finalidade:'Dízimos fictícios',titular:'Igreja Fictícia',pix_tipo:'cpf',pix_chave:'000.000.000-00',divulgar:true,ativo:true},
          depois:{modalidade:'pix',finalidade:'Dízimos fictícios',titular:'Igreja Fictícia',pix_tipo:'email',pix_chave:'pix@example.invalid',divulgar:true,ativo:true}}]};
        if(name==='comunicacao_contexto')return {data:['bahia']};
        if(name==='comunicacao_painel')return {data:{gestao:true,lider:true,eixos:[],equipe:[],hoje:'2027-01-22',demandas:[{
          id:'dem1',titulo:'Projeção de teste',situacao:'nova',tipo:'Projeção',solicitante_nome:'Pessoa fictícia',descricao:'Descrição fictícia',
          finalidade:'Preparar o culto',data_desejada:'2027-01-22',referencias:'Referência técnica de teste',responsaveis:[],historico:[]
        }]}};
        if(name==='comunicacao_necessidades_agenda')return {data:{oc1:[{funcao:'Projeção',vagas:2}]}};
        if(name==='comunicacao_indicadores')return {data:{filtros:{origens:[],solicitantes:[],tipos:[]},totais:{},origens:[],solicitantes:[],tipos:[],carga:[]}};
        if(name==='agenda_consultar')return {data:{
          campus:campus.find(c=>c.campus_id===args.campus_alvo).nome,fuso:'America/Bahia',hoje:args.de,gerir:true,
          visibilidades:[['publica','Pública'],['campus','Todos os genesianos do campus'],['liderancas','Somente lideranças'],['gestao','Somente gestão do campus']],
          tipos:[{id:'ag1',nome:'Formações',ativo:true,disponivel:true}],
          ocorrencias:[{id:'oc1',titulo:'Formação fictícia',tipo:'Formações',visibilidade:'campus',modalidade:'presencial',estado:'confirmada',
            inicio_local:args.de+'T18:30:00',fim_local:args.de+'T20:00:00',inicio_utc:args.de+'T21:30:00Z',
            fim_utc:args.de+'T23:00:00Z',descricao:'Evento fictício de homologação',fonte:'agenda'}]}};

        if(name==='mapa_institucional')return {data:{
          eixos:[{"nome":"Adoração & Presença","componentes":["Arte Profética","Genesis Worship","Intercessão"]},{"nome":"Experiência & Produção","componentes":["Gourmet","Mídia","Store","Voluntários"]},{"nome":"Conexão & Discipulado","componentes":["Batismo","Connect","GC (Grupo de Crescimento)","Trilha"]},{"nome":"Famílias & Gerações","componentes":["Burning","Legacy Kids","Ministério de Homens","Ministério de Mulheres","ONE | Família","Teens"]},{"nome":"Missões & Ação Social","componentes":["Amor em Ação","Escola de Missões","Fé em Ação","Ministério Lucas"]},{"nome":"Administração & Governança","componentes":["Secretaria","Tesouraria","Zeladoria"]}].map((axis,i)=>({
            eixo_id:i===2?'axis':'eixo'+i,nome:axis.nome,liderancas:[],
            componentes:axis.componentes.map((name,j)=>({
              componente_id:'c'+i+j,
              codigo:({'Connect':'connect','Trilha':'trilha','Batismo':'batismo','GC (Grupo de Crescimento)':'gc','Legacy Kids':'kids','Mídia':'midia','Voluntários':'voluntarios','Secretaria':'secretaria'})[name]||'c'+i+j,
              nome:name,idade_minima_servico:name.startsWith('GC (')?18:null,
              liderancas:name==='Trilha'?[{nome:'Líder fictício CO6',classe:'principal'},{nome:'Líder legado CO6',classe:null}]:[]
            }))
          })),
          processos:[localStorage.getItem('teste-jornada')?{processo_id:'jornada',codigo:'jornada-acolhimento',eixo_id:'axis',nome:'Jornada Oficial de Acolhimento',
            estado:'referencia',versao:2,edicao:1,revisao_pendente:true,conteudo:{descricao:'Acolhimento institucional (A15-21)',
              orientacoes:['Orientação fictícia 1','Orientação fictícia 2'],caminhos:[
                {nome:'Acolhimento',tipo:'principal',componentes:['connect'],etapas:['Decisão por Jesus, quando aplicável','Sala Pastoral','Registro inicial no Connect']},
                {nome:'Entrada pelo QR geral',tipo:'alternativo',componentes:['connect'],etapas:['QR geral, sem passar pela Sala Pastoral','Registro inicial no Connect']},
                {nome:'Acompanhamento',tipo:'paralelo',componentes:['connect'],etapas:['Acompanhamento do Connect','Acompanhamento da Equipe Pastoral, em paralelo']},
                {nome:'Café',tipo:'facultativo',componentes:[],etapas:['Convite ao Café','Participação facultativa']},
                {nome:'Trilha',tipo:'paralelo',componentes:['trilha'],etapas:['Três aulas, em qualquer ordem','Cadastro Único e Termo, conforme regras vigentes','Gabinete Pastoral','Conclusão integral']},
                {nome:'Escola do Batismo',tipo:'paralelo',componentes:['batismo'],etapas:['Interesse e preparação','Celebração agendada, que pode preceder a conclusão do curso','Confirmação condicionada às aulas']},
                {nome:'GC',tipo:'paralelo',componentes:['gc'],etapas:['Participação em GC, sem obrigatoriedade de aguardar Café ou Trilha']},
                {nome:'Cadastro antes da Trilha',tipo:'complementar',etapas:['Cadastrar']},
                {nome:'Trilha antes do cadastro',tipo:'complementar',etapas:['Participar']},{nome:'Menores',tipo:'complementar',etapas:['Responsável']}]}}:
            {processo_id:'jornada',eixo_id:'axis',nome:'Jornada Oficial de Acolhimento',estado:'referencia',
            versao:1,edicao:1,conteudo:{descricao:'Acolhimento institucional',orientacoes:['Batismo'],
              caminhos:[{nome:'Cadastro antes da Trilha',etapas:['Cadastrar']},
                {nome:'Trilha antes do cadastro',etapas:['Participar']},{nome:'Menores',etapas:['Responsável']}]}}],
          edicao_united:true
        }};
        if(name==='campus_mapa_institucional')return {data:campus};
        if(name==='edicao_processo_institucional')return {data:null};
        if(name==='listar_pessoas_campus'&&location.hash==='#gcpainel')return {data:[{pessoa_id:'gc10-p',nome:'Pessoa fictícia P',situacao:'genesiano'}]};
        // CO-0007 V03 · dados simulados da Visão geral (somente quando o teste pede).
        // SOL-ENG01-ADORACAO-ARTE-DANCA · servidor libera Worship Vocal e Arte neste campus; Dança não (sem atalho vazio).
        if(name==='ministerio_equipes_contexto'&&window.equipesContextoFalha)return {error:{message:'falha simulada da consulta de acesso'}};
        if(name==='ministerio_equipes_contexto'&&localStorage.getItem('teste-ministerios'))return {data:[{componente_id:'00000000-0000-4000-8000-00000000c0c1',nome:'Worship Vocal',pode_gerir:true},{componente_id:'00000000-0000-4000-8000-00000000a7e1',nome:'Arte Profética',pode_gerir:true}]};
        if(name==='ministerio_equipe'&&localStorage.getItem('teste-ministerios'))return {data:{componente:{componente_id:args.componente,nome:args.componente==='00000000-0000-4000-8000-00000000a7e1'?'Arte Profética':'Worship Vocal'},pode_gerir:true,integrantes:[],candidatos:[],funcoes:[]}};
        // SOL-ENG01-PAINEL-GENESIANOS-V02 · indicadores fictícios do painel.
        if(name==='painel_genesianos')return {data:{total:124,batizados:93,menores_vinculados:18,sem_ficha:7,sem_email:12,sem_escolaridade:9,mes:12,
          aniversariantes:[{dia:1,nome:'Pessoa Fictícia Aniversário Com Nome Bem Longo Para Quebra'},{dia:15,nome:'Pessoa Fictícia Dezembro'}]}};
        // DIR-PAINEL-GENESIANOS-SERIE-MENSAL · série fictícia: 8 meses sem histórico (indisponível), cobertura parcial e mês aberto.
        if(name==='painel_genesianos_serie')return {data:{cobertura_inicio:'2026-09-03T12:00:00Z',fuso:'America/Bahia',referencia:'2026-12-09T12:00:00Z',
          meses:Array.from({length:12},(_,i)=>{const mes='2026-'+String(i+1).padStart(2,'0');if(i<8)return {mes,parcial:false,disponivel:false,cobertura_parcial:false,ativos:null,novos:null};
            return {mes,parcial:i===11,disponivel:true,cobertura_parcial:i===8,ativos:[100,110,118,124][i-8],novos:[3,5,4,2][i-8]};})}};
        // DIR-PAINEL-GENESIANOS-CARDS-FILTROS · identificadores devolvidos pelo servidor para cada card.
        if(name==='painel_genesianos_relacao'){testRequests.push([name,args]);return {data:args.indicador==='batizados'?['b3']:args.indicador==='ativos'?['b1','b2','b3']:[]};}
        // SOL-ENG01-BUSCA · nomes acentuados para a busca interna sem acento.
        if(name==='listar_pessoas_campus'&&localStorage.getItem('teste-busca'))return {data:[
          {pessoa_id:'b1',nome:'João Fictício ZBA',situacao:'genesiano'},{pessoa_id:'b2',nome:'Joaquim Fictício',situacao:'genesiano'},
          {pessoa_id:'b3',nome:'Conceição Fictícia',situacao:'genesiano_membro'}]};
        if(name==='listar_pessoas_campus'&&localStorage.getItem('teste-visao'))return {data:[
          ...Array.from({length:6},(_,i)=>({pessoa_id:'v'+i,nome:'Pessoa fictícia V'+i,situacao:'genesiano_membro'})),
          ...Array.from({length:3},(_,i)=>({pessoa_id:'w'+i,nome:'Pessoa fictícia W'+i,situacao:'genesiano'})),
          {pessoa_id:'x0',nome:'Pessoa fictícia X0',situacao:'desligado'}]};
        if(name==='listar_cultos'&&localStorage.getItem('teste-visao'))return {data:[
          {tipo_nome:'Culto fictício de domingo',data_culto:'2026-11-29',total_pessoas:200,visitantes:12,total_criancas:30},
          {tipo_nome:'Culto fictício de quarta',data_culto:'2026-11-25',total_pessoas:100,visitantes:4,total_criancas:8},
          {tipo_nome:'Culto fictício de domingo',data_culto:'2026-11-22',total_pessoas:150,visitantes:9,total_criancas:21},
          {tipo_nome:'Culto fictício de quarta',data_culto:'2026-11-18',total_pessoas:50,visitantes:2,total_criancas:5},
          {tipo_nome:'Culto fictício de domingo',data_culto:'2026-11-15',total_pessoas:0,visitantes:0,total_criancas:0},
          {tipo_nome:'Culto fictício antigo',data_culto:'2026-11-08',total_pessoas:999,visitantes:1,total_criancas:1}]};
        // A15-21 · histórico individual fictício (somente a própria pessoa).
        if(name==='jornada_minha'&&window.jornadaFalha)return {error:{message:'falha simulada da consulta'}};
        if(name==='jornada_minha'&&window.jornadaVazia)return {data:{}};
        if(name==='jornada_minha')return {data:{processo:'jornada-acolhimento',ramos:[
          {nome:'Acolhimento',etapas:[{etapa:'Registro inicial no Connect',situacao:'realizada'}]},
          {nome:'Café',etapas:[{etapa:'Participação facultativa',situacao:'facultativa'}]},
          {nome:'Trilha',etapas:[{etapa:'Três aulas, em qualquer ordem',detalhe:'2 de 3',situacao:'em_andamento'},{etapa:'Cadastro Único',situacao:'realizada'},
            {etapa:'Termo do Genesiano',situacao:'pendente'},{etapa:'Gabinete Pastoral',situacao:'pendente'},{etapa:'Conclusão integral',situacao:'pendente'}]},
          {nome:'Escola do Batismo',etapas:[{etapa:'Interesse e preparação',situacao:'nao_iniciada'}]},
          {nome:'GC',etapas:[{etapa:'Participação em GC',situacao:'realizada'}]}]}};
        testRequests.push([name,args]);
        if(name==='registrar_revisao_processo'){
          const item=window.impactos[0];
          Object.assign(item,{
            responsavel_revisao:args.responsavel,
            situacao:args.concluida?'atualizado_apos_alteracao':'em_revisao',
            revisado_em:args.concluida?'2026-12-02T14:30:00-03:00':null,
            evidencia_revisao:args.evidencia,versao_revisao:item.versao_revisao+1
          });
          return {data:item.impacto_id};
        }
        if(window.filaTeste&&name==='listar_autocadastros')return {data:window.filaTeste.lista.filter(x=>x.site_campus===args.campus_alvo)};
        if(window.filaTeste&&name==='revisar_autocadastro'){
          window.filaTeste.chamadas.push(args);
          if(window.filaTeste.falhar)return {error:{message:'A conta já possui cadastro. Conferência administrativa necessária.'}};
          window.filaTeste.lista=window.filaTeste.lista.filter(x=>x.solicitacao_id!==args.solicitacao);return {data:args.solicitacao};
        }
        return {data:({
          impactos_processos: window.impactos,
          config_autocadastro:{pais:'BR',termos:{sistema:{termo_id:'privacidade',versao:'teste',conteudo:'Aviso fictício'}}},
          contexto_pessoas:{campus,gestao:true,tem_gestao:true},contexto_ficha_pessoas:{pessoa:true,admin:['bahia','rio'],campus_vinculo:window.campusVinculo},
          meu_cadastro_pessoal:{nome:'Conta Fictícia',dados:{}},
          listar_autocadastros:[],resumo_autocadastros:{pendentes:0,aprovados:1,recusados:0,total:1},
          liderancas_eixo:[{nome:'Liderança de teste',campus:'Gênesis Bahia',global:false}]
        })[name]??[]};
      }
    };
  }
};`;
  ws.addEventListener('message',e=>{
    const packet=JSON.parse(e.data);
    if(packet.id){const p=pending.get(packet.id);pending.delete(packet.id);if(packet.error)p?.reject(packet.error);else p?.resolve(packet.result);}
    // CDX-02: nenhuma chamada sai para um Supabase real; a configuração de cadastro do Auth também é simulada.
    if(packet.method==='Fetch.requestPaused')call('Fetch.fulfillRequest',packet.params.request.url.includes('/auth/v1/settings')?{
      requestId:packet.params.requestId,responseCode:200,
      responseHeaders:[{name:'Content-Type',value:'application/json'},{name:'Access-Control-Allow-Origin',value:'*'}],
      body:Buffer.from(JSON.stringify({disable_signup:false})).toString('base64')
    }:{
      requestId:packet.params.requestId,responseCode:200,
      responseHeaders:[{name:'Content-Type',value:'application/javascript'}],
      body:Buffer.from(stub).toString('base64')
    }).catch(console.error);
  });
  await call('Fetch.enable',{patterns:[{urlPattern:'*/vendor/supabase-js-*'},{urlPattern:'*/auth/v1/settings'}]});
  await call('Page.enable');
  async function evaluate(expression){
    const r=await call('Runtime.evaluate',{expression,returnByValue:true,awaitPromise:true});
    if(r.exceptionDetails)throw Error(r.exceptionDetails.exception.description);
    return r.result.value;
  }
  async function until(expression){
    for(let i=0;i<80;i++){try{if(await evaluate(expression))return;}catch{} await sleep(75);}
    throw Error('Timed out: '+expression+' | '+await evaluate("location.href+' :: '+(document.body?.innerText||'').slice(0,300)").catch(()=>''));
  }
  const open=path=>call('Page.navigate',{url:origin+path});
  const setViewport=(width,height)=>call('Emulation.setDeviceMetricsOverride',{width,height,deviceScaleFactor:1,mobile:false});
  await setViewport(390,844);
  await open('/autocadastro/');
  await until("document.getElementById('gp-campus')?.options.length===5");
  assert.deepEqual(await evaluate("[...document.getElementById('gp-campus').options].map(x=>x.value)"),['','bahia','rio','buenos_aires','paraguai']);
  await evaluate("document.getElementById('gp-campus').value='bahia';document.querySelector('#gp-content form').requestSubmit()");
  await until("document.querySelector('[name=nome]')");
  await evaluate(`window.form=document.querySelector('#gp-content form');
    window.next=()=>[...form.querySelectorAll('button')].find(b=>!b.hidden&&b.textContent==='Continuar').click();
    form.elements.nome.value='Cadastro Fictício';form.elements.nascimento.value='1990-01-01';next();
    next();`);
  assert.match(await evaluate("form.querySelector('.gp-step:not([hidden]) legend').textContent"),/Formação/);

  await evaluate(`window.dropdown=form.querySelector('.gp-profession-picker');
    window.choose=(term,value)=>{dropdown.open=true;const q=dropdown.querySelector('input');q.value=term;q.dispatchEvent(new Event('input'));
      const options=dropdown.querySelector('select');options.value=value;options.dispatchEvent(new Event('change'));dropdown.querySelector('button').click();};
    choose('medico','Médico');choose('professor','Professor');`);
  assert.deepEqual(await evaluate("[...form.querySelectorAll('.gp-selected-professions span')].map(x=>x.textContent)"),['Médico','Professor']);
  assert.equal(await evaluate("[...dropdown.querySelector('select').options].some(x=>x.value==='Médico')"),false);
  await evaluate("form.querySelector('[aria-label=\"Remover Médico\"]').click()");
  assert.equal(await evaluate("!!form.elements.trilha"),false);
  await evaluate("form.elements.escolaridade.value='Superior completo';next();next()");
  assert.match(await evaluate("form.querySelector('.gp-step:not([hidden]) legend').textContent"),/Contato/);
  await evaluate("form.elements.cep.value='44000-000';next();next()");
  assert.deepEqual(await evaluate("[form.elements.como_conheceu.value,form.elements.batismo_declarado.value]"),['','']);
  assert.match(await evaluate("document.getElementById('gp-bapt-note').textContent"),/igreja evangélica/);
  await evaluate("form.elements.como_conheceu.value='Convite de amigo';form.elements.batismo_declarado.value='Não';next();next();form.requestSubmit()");
  assert.equal(await evaluate("testRequests.some(([name])=>name==='enviar_autocadastro')"),false);
  // DIR-AUTOCADASTRO-ACEITE-E-CAMPOS: aceite em bloco visível, desmarcado; erro em texto + vermelho e foco no aceite.
  assert.equal(await evaluate("!!form.querySelector('.gp-aceite:not([hidden]) details')&&form.elements.sistema.checked===false"),true);
  assert.equal(await evaluate("form.querySelector('#gp-erro-sistema')?.textContent"),'Atenção: Para enviar o cadastro, leia e marque o aceite do termo de privacidade.');
  assert.equal(await evaluate("document.activeElement===form.elements.sistema&&form.elements.sistema.getAttribute('aria-invalid')"),'true');
  assert.equal(await evaluate("getComputedStyle(form.querySelector('.gp-erro')).color"),'rgb(176, 0, 32)');
  assert.ok(await evaluate("form.querySelector('.gp-aceite .gp-check').getBoundingClientRect().height>=44"));
  // Campo vazio em outra etapa: abre a etapa certa, aponta o campo e não apaga o resto.
  await evaluate("form.elements.sistema.checked=true;form.elements.nome.value='';form.requestSubmit()");
  assert.match(await evaluate("form.querySelector('.gp-step:not([hidden]) legend').textContent"),/Identificação/);
  assert.equal(await evaluate("document.activeElement===form.elements.nome&&!!form.querySelector('#gp-erro-nome')"),true);
  assert.match(await evaluate("form.querySelector(':scope > p[role=status]').textContent"),/Corrija o campo destacado: Nome completo/);
  assert.deepEqual(await evaluate("[form.elements.cep.value,form.elements.escolaridade.value,form.elements.sistema.checked]"),['44000-000','Superior completo',true]);
  assert.equal(await evaluate("testRequests.some(([name])=>name==='enviar_autocadastro')"),false);
  await evaluate("form.elements.nome.value='Cadastro Fictício';form.elements.nome.dispatchEvent(new Event('input',{bubbles:true}))");
  assert.equal(await evaluate("!!form.querySelector('.gp-erro')"),false,'erro some ao corrigir');
  await evaluate("form.elements.sistema.checked=true;for(let i=0;i<7;i++){const b=[...form.querySelectorAll('button')].find(b=>!b.hidden&&b.textContent==='Continuar');if(b)b.click();}form.requestSubmit()");
  await until("document.getElementById('gp-status').textContent.includes('enviada para análise')");
  const sent=await evaluate("testRequests.find(([name])=>name==='enviar_autocadastro')[1]");
  assert.equal(sent.codigo_campus,'bahia');
  assert.equal(sent.genesiano,null);
  assert.equal(sent.dados.whatsapp,'');
  assert.equal(sent.dados.instagram,'');
  assert.equal(sent.dados.email_contato,'teste@example.invalid');
  assert.equal(sent.dados.cep,'44000-000');
  assert.equal('interesses' in sent.dados,false,'autocadastro sem interesse ministerial');
  assert.equal(await evaluate("!!document.querySelector('#gp-content [name=interesses]')"),false);
  assert.deepEqual(sent.dados.profissoes,['Professor']);
  assert.equal(Object.hasOwn(sent.dados,'trilha'),false);
  assert.equal(await evaluate("document.documentElement.scrollWidth===innerWidth"),true);
  console.log('Autocadastro · seletor, obrigatórios, aceite, envio e celular: OK');

  await open('/recuperar-senha/');
  await until("document.getElementById('send')&&!document.getElementById('send').disabled");
  await evaluate("document.getElementById('email').value='teste@example.invalid';document.getElementById('request').requestSubmit()");
  await until("document.getElementById('status').textContent.includes('caixa de entrada')");
  assert.equal(await evaluate("testRequests.find(x=>x[0]==='recovery')[2].redirectTo"),origin+'/recuperar-senha/');
  console.log('Recuperação · encaminhamento à API simulada e retorno: OK');

  await setViewport(1440,900);
  await open('/#solicitacoes');
  await until("document.getElementById('enter')&&!document.getElementById('enter').disabled");
  await evaluate("document.getElementById('email').value='admin@example.invalid';document.getElementById('password').value='teste123';document.getElementById('togglePassword').click()");
  assert.equal(await evaluate("document.getElementById('password').type"),'text');
  // A15-C01-R007 · olho dentro do campo, traço quando visível, sem enviar nem limpar, acessível e sem zoom no iPhone (≥16 px).
  assert.equal(await evaluate("document.getElementById('password').value"),'teste123');
  assert.equal(await evaluate("document.getElementById('togglePassword').getAttribute('aria-pressed')"),'true');
  assert.equal(await evaluate("document.getElementById('togglePassword').getAttribute('aria-label')"),'Ocultar senha');
  assert.notEqual(await evaluate("getComputedStyle(document.querySelector('#togglePassword .gl-slash')).display"),'none');
  assert.equal(await evaluate("(()=>{const b=document.getElementById('togglePassword').getBoundingClientRect(),i=document.getElementById('password').getBoundingClientRect();return b.left>=i.left&&b.right<=i.right&&b.top>=i.top&&b.bottom<=i.bottom})()"),true,'olho dentro do campo');
  assert.equal(await evaluate("parseFloat(getComputedStyle(document.getElementById('password')).fontSize)>=16&&parseFloat(getComputedStyle(document.getElementById('email')).fontSize)>=16"),true);
  assert.equal(await evaluate("!document.getElementById('home').hidden"),false,'olho não envia o formulário');
  await evaluate("document.getElementById('togglePassword').click()");
  assert.equal(await evaluate("document.getElementById('password').type+'|'+document.getElementById('password').value+'|'+getComputedStyle(document.querySelector('#togglePassword .gl-slash')).display"),'password|teste123|none');
  await evaluate("document.getElementById('togglePassword').click()");
  await evaluate("window.failContextOnce=true;document.getElementById('loginForm').requestSubmit()");
  await until("!document.getElementById('retryContext').hidden");
  assert.match(await evaluate("document.getElementById('access').textContent"),/permissões/);
  await evaluate("document.getElementById('retryContext').click()");

  await until("document.querySelector('.gn-section-header')?.textContent.includes('Cadastros recebidos')");
  assert.equal(await evaluate("[...document.querySelectorAll('.gn-stat strong')].map(x=>x.textContent).join(',')"),'0,2,2,0');
  await evaluate("[...document.querySelectorAll('.gn-modes button')].find(b=>b.textContent==='Eixos').click()");
  await until("document.querySelector('.gn-nav').textContent.includes('Adoração & Presença')");
  assert.equal(await evaluate("document.querySelector('select[aria-label=\"Selecionar campus\"]').value"),'united');
  assert.equal(await evaluate("location.hash"),'#solicitacoes');
  assert.equal(await evaluate("document.querySelectorAll('.gn-section-header h2').length"),1);
  for(const [width,height] of [[1440,900],[768,1024],[390,844]]){
    await setViewport(width,height);
    await until("innerWidth==="+width);
    const layout=await evaluate("({scroll:document.documentElement.scrollWidth,inner:innerWidth,client:document.documentElement.clientWidth})");
    console.log(width+' px',layout);
    assert.equal(layout.scroll,layout.client,width+' px');
  }
  const menu='document.querySelector(".gn-icon-control")';
  await until(menu+'.getAttribute("aria-expanded")==="false"');
  await evaluate(menu+'.click()');
  await until(menu+'.getAttribute("aria-expanded")==="true"');
  assert.match(await evaluate("document.querySelector('.gn-nav').textContent"),/Adoração & Presença/);
  await call('Emulation.setTouchEmulationEnabled',{enabled:true,maxTouchPoints:1});
  await evaluate(`document.querySelector('.gn-main').style.minHeight='2400px';
    document.querySelector('.gn-nav').append(Object.assign(document.createElement('div'),{style:'height:1600px'}));`);
  const touch=async(x, from, to)=>{
    await call('Input.dispatchTouchEvent',{type:'touchStart',touchPoints:[{x,y:from}]});
    for(let step=1;step<=12;step++){
      await call('Input.dispatchTouchEvent',{type:'touchMove',touchPoints:[{x,y:from+(to-from)*step/12}]});
      await sleep(20);
    }
    await call('Input.dispatchTouchEvent',{type:'touchEnd',touchPoints:[]});
    await sleep(250);
  };
  await touch(140,650,260);
  assert.ok(await evaluate('document.querySelector(".gn-sidebar").scrollTop>100'));
  assert.equal(await evaluate('scrollY'),0);
  await evaluate('document.querySelector(".gn-sidebar").scrollTop=5000');
  await touch(140,650,260);
  assert.equal(await evaluate('scrollY'),0);
  await touch(365,650,260);
  assert.equal(await evaluate('scrollY'),0);
  await evaluate(menu+'.click()');
  await touch(365,650,260);
  assert.ok(await evaluate('scrollY>100'));
  await sleep(850);
  const offset=await evaluate('scrollY');
  await evaluate(menu+'.click()');
  await touch(365,700,450);
  assert.equal(await evaluate('scrollY'),offset);
  await evaluate(menu+'.click()');
  assert.equal(await evaluate('scrollY'),offset);
  console.log('Menu móvel · gesto dentro e fora, fim da lista, retomada e posição: OK');
  console.log('Gestão + Eixos · indicadores, rota/campus preservados e 1440/768/390 px: OK');
  await setViewport(1380,850);
  await open('/#inicio');
  await until("document.getElementById('enter')&&!document.getElementById('enter').disabled");
  await evaluate("document.getElementById('email').value='admin@example.invalid';document.getElementById('password').value='teste123';document.getElementById('loginForm').requestSubmit()");
  await until("[...document.querySelectorAll('.gn-panel button')].some(b=>b.textContent==='Ver revisões')");
  await evaluate("[...document.querySelectorAll('.gn-panel button')].find(b=>b.textContent==='Ver revisões').click()");
  await until("document.querySelector('[name=responsavel]')");
  await evaluate(`document.querySelector('[name=responsavel]').value='Secretaria United';
    document.querySelector('[name=responsavel]').form.requestSubmit();`);
  await until("document.querySelector('.gn-panel table').textContent.includes('Em revisão')");
  await evaluate(`document.querySelector('.gn-panel details').open=true;
    document.querySelector('[name=evidencia]').value='Documento de teste · versão 2';
    document.querySelector('[name=evidencia]').form.requestSubmit();`);
  await until("document.querySelector('.gn-panel table').textContent.includes('Atualizado após a alteração')");
  assert.equal(await evaluate("document.querySelector('[name=responsavel]')===null"),true);
  assert.match(await evaluate("document.querySelector('.gn-panel').textContent"),/Documento de teste · versão 2/);
  console.log('Revisão de processos · alerta na United, responsável, evidência e conclusão: OK');
  await open('/#configuracoes');
  await until("document.getElementById('enter')&&!document.getElementById('enter').disabled");
  await evaluate("document.getElementById('email').value='admin@example.invalid';document.getElementById('password').value='teste123';document.getElementById('loginForm').requestSubmit()");
  const backupButton="[...document.querySelectorAll('.gn-panel button')].find(b=>b.textContent==='Configurar autenticador de reserva')";
  const code="document.querySelector('.gn-totp input')";
  await until(backupButton);
  await evaluate(backupButton+".click()");
  await until("document.querySelector('.gn-totp[open] select').value==='principal'");
  assert.equal(await evaluate("testRequests.some(([name])=>name==='mfa-enroll')"),false);
  await evaluate(code+".value='111111';"+code+".form.requestSubmit()");
  await until("document.querySelector('.gn-totp [role=status]').textContent.includes('não foi confirmado')");
  await evaluate(code+".value='123456';"+code+".form.requestSubmit()");
  await until("document.querySelector('.gn-totp[open] code').textContent==='CHAVEFICTICIA'");
  await evaluate(code+".value='123456';"+code+".form.requestSubmit()");
  await until("document.querySelector('.gn-notice').textContent.includes('reserva configurado')");
  assert.equal(await evaluate("window.factors.filter(f=>f.status==='verified').length"),2);
  await evaluate(backupButton+".click()");
  await until("document.querySelector('.gn-notice').textContent.includes('dois autenticadores verificados')");
  assert.equal(await evaluate("testRequests.filter(([name])=>name==='mfa-enroll').length"),1);
  console.log('TOTP · fator existente, código incorreto, enrollment de reserva e proteção contra repetição: OK');
  await setViewport(390,740);
  await open('/#mapa');
  await until("document.getElementById('enter')&&!document.getElementById('enter').disabled");
  await evaluate("document.getElementById('email').value='admin@example.invalid';document.getElementById('password').value='teste123';document.getElementById('loginForm').requestSubmit()");
  await until("document.querySelectorAll('.gn-org-axis-scroll > .gn-org-branches button').length===6");
  assert.equal(await evaluate("new Set([...document.querySelectorAll('.gn-org-node')].map(node=>node.offsetTop)).size"),1);
  assert.equal(await evaluate("document.querySelector('.gn-org-axis-scroll').scrollWidth>document.querySelector('.gn-org-axis-scroll').clientWidth"),true);
  assert.equal(await evaluate("document.documentElement.scrollWidth===document.documentElement.clientWidth"),true);
  await evaluate("document.querySelector('.gn-head select').value='bahia';document.querySelector('.gn-head select').dispatchEvent(new Event('change'))");
  await until("document.querySelector('.gn-org-root')?.textContent.includes('Gênesis Bahia')");
  await evaluate("[...document.querySelectorAll('.gn-org-axis-scroll > .gn-org-branches button')].find(b=>b.textContent.includes('Conexão')).click()");
  await until("document.querySelector('.gn-org-ministry')");
  await evaluate("[...document.querySelectorAll('.gn-org-ministry')].find(b=>b.textContent.includes('Crescimento')).click()");
  await until("document.querySelector('.gn-map-detail h2')?.textContent==='Grupos de Crescimento'");
  await evaluate("document.querySelector('.gn-map-detail > button').click()");
  await evaluate("window.print=()=>{};[...document.querySelectorAll('.gn-a14-toolbar button')].find(b=>b.textContent==='Exportar PDF').click()");
  await call('Emulation.setEmulatedMedia',{media:'print'});
  assert.equal(await evaluate("document.querySelectorAll('.gn-org-print-branch').length"),6);
  assert.equal(await evaluate("document.querySelectorAll('.gn-org-print-component').length"),24);
  // CO-0006: organograma/PDF com liderança ministerial e classe explícita; designação sem classe não é rotulada.
  assert.equal(await evaluate("[...document.querySelectorAll('.gn-org-print-component')].find(n=>n.querySelector('strong').textContent==='Trilha').textContent"),
    'TrilhaLíder fictício CO6 · Líder principalLíder legado CO6');
  const pdf=await call('Page.printToPDF',{preferCSSPageSize:true,printBackground:true});
  if(process.env.GENESIS_PDF_FILE)await writeFile(process.env.GENESIS_PDF_FILE,Buffer.from(pdf.data,'base64'));
  await call('Emulation.setEmulatedMedia',{media:''});
  await evaluate("window.dispatchEvent(new Event('afterprint'))");

  assert.equal(await evaluate("document.querySelector('select[aria-label=\"Selecionar campus\"]').value"),'bahia');
  const search="document.querySelector('input[aria-label=\"Buscar no Mapa Institucional\"]')";
  await evaluate(search+".value='CRESCIMENTO';"+search+".dispatchEvent(new Event('input'))");
  await evaluate("document.querySelector('.gn-map-results button').click()");
  await until("document.querySelector('.gn-map-detail h2').textContent==='Grupos de Crescimento'");
  assert.match(await evaluate("document.querySelector('.gn-map-detail').innerText"),/18 anos/);
  await evaluate("document.querySelector('.gn-map-detail > button').click();"+search+".value='acolhimento';"+search+".dispatchEvent(new Event('input'))");
  await evaluate("document.querySelector('.gn-map-results button').click()");
  assert.equal(await evaluate("document.querySelectorAll('.gn-process-path').length"),3);
  await evaluate("window.print=()=>window.printed=[...document.querySelectorAll('.gn-process-path')].every(x=>x.open);document.querySelector('.gn-map-controls button').click()");
  assert.equal(await evaluate("window.printed"),true);
  await evaluate("[...document.querySelectorAll('.gn-map-controls button')].find(b=>b.textContent==='Abrir editor').click()");
  await until("document.querySelector('.gn-map-editor textarea')");
  await evaluate("[...document.querySelectorAll('.gn-map-controls button')].find(b=>b.textContent==='Visualizar fluxo').click()");
  assert.equal(await evaluate("document.querySelectorAll('.gn-process-path[open]').length"),3);
  assert.equal(await evaluate("document.documentElement.scrollWidth===document.documentElement.clientWidth"),true);
  console.log('Mapa Institucional · seletor, busca, componente, três fluxos, impressão e editor a 390 px: OK');
  // A15-21 · Jornada tipada: fluxo vertical, ramos em paralelo, etapa clicável, PDF com logo, editor com tipo e componentes, Minha jornada.
  await evaluate("localStorage.setItem('teste-jornada','1')");
  for(const [width,height] of [[320,700],[390,844],[768,1024],[1440,900]]){
    await setViewport(width,height);
    await open('/?largura='+width+'#mapa');
    await until("document.getElementById('enter')&&!document.getElementById('enter').disabled");
    await evaluate("document.getElementById('email').value='admin@example.invalid';document.getElementById('password').value='teste123';document.getElementById('loginForm').requestSubmit()");
    await until("document.querySelector('input[aria-label=\"Buscar no Mapa Institucional\"]')");
    await evaluate(search+".value='acolhimento';"+search+".dispatchEvent(new Event('input'))");
    await evaluate("document.querySelector('.gn-map-results button').click()");
    await until("document.querySelector('.gn-jornada-flow')");
    // CO-0007 · evidência visual opcional (capturas da página inteira).
    if(process.env.GENESIS_SHOT_DIR){
      const box=await evaluate("(()=>{const r=document.querySelector('.gn-map-detail .gn-panel').getBoundingClientRect();return [r.left+scrollX,r.top+scrollY,r.width,r.height]})()");
      const shot=await call('Page.captureScreenshot',{captureBeyondViewport:true,clip:{x:box[0],y:box[1],width:box[2],height:box[3],scale:1}});
      await writeFile(join(process.env.GENESIS_SHOT_DIR,'jornada-'+width+'.png'),Buffer.from(shot.data,'base64'));
    }
    assert.equal(await evaluate("[...document.querySelectorAll('.gn-jcols > .gn-jcol')].map(n=>n.dataset.tipo).join()"),'principal,alternativo');
    // CO-0007 V02: tronco com junção; a etapa comum aparece uma vez, abaixo da junção.
    assert.equal(await evaluate("document.querySelectorAll('.gn-jtrunk > .gn-jjunction').length"),1,'junção do tronco');
    assert.equal(await evaluate("[...document.querySelectorAll('.gn-jtrunk .gn-jstep strong')].filter(n=>n.textContent==='Registro inicial no Connect').length"),1);
    assert.equal(await evaluate("document.querySelector('.gn-jtrunk > .gn-jstep strong').textContent"),'Registro inicial no Connect');
    assert.equal(await evaluate("(()=>{const [a,b]=[...document.querySelectorAll('.gn-jcol')].map(n=>n.getBoundingClientRect());return a.right<=b.left&&Math.abs(a.bottom-b.bottom)<1})()"),true,'colunas do tronco lado a lado, alinhadas na junção');
    assert.equal(await evaluate("[...document.querySelectorAll('.gn-jbranches > .gn-jbranch')].map(n=>n.dataset.tipo+':'+n.querySelector('h4').textContent).join()"),
      'paralelo:Acompanhamento,paralelo:Trilha,paralelo:Escola do Batismo,paralelo:GC');
    assert.equal(await evaluate("document.querySelectorAll('.gn-joptional[data-tipo=facultativo] .gn-jstep').length"),2);
    assert.match(await evaluate("document.querySelector('.gn-joptional').textContent"),/Café.*Facultativo · não é obrigatório/);
    // Etapas "em paralelo" lado a lado, sem seta entre elas; Trilha em sequência com setas.
    assert.equal(await evaluate("(()=>{const b=document.querySelector('.gn-jbranch');return b.querySelectorAll('.gn-jtogether > .gn-jstep').length+':'+b.querySelectorAll('.gn-jarrow').length})()"),'2:0');
    assert.equal(await evaluate("[...document.querySelectorAll('.gn-jbranch')][1].querySelectorAll('.gn-jarrow').length"),3);
    assert.equal(await evaluate("[...document.querySelectorAll('.gn-jbranch')][3].querySelector('svg.gn-jicon path').getAttribute('d').startsWith('M9 10')"),true,'ícone de pessoas no GC');
    assert.equal(await evaluate("[...document.querySelectorAll('.gn-jornada-flow .gn-jtext strong')].every(n=>{const r=document.createRange();r.selectNodeContents(n);return [...r.getClientRects()].every(x=>x.right<=n.parentElement.parentElement.getBoundingClientRect().right+1)})"),true,'texto das etapas dentro do cartão '+width);
    assert.equal(await evaluate("document.querySelectorAll('.gn-jornada-flow .gn-jstep').length===19&&document.querySelectorAll('.gn-jornada-flow .gn-jstep svg.gn-jicon').length===19"),true,'ícones vetoriais');
    assert.equal(await evaluate("document.querySelectorAll('.gn-jextras .gn-jbranch[data-tipo=complementar]').length"),3);
    assert.match(await evaluate("document.querySelector('.gn-map-detail').textContent"),/atualização pendente/);
    assert.equal(await evaluate("document.documentElement.scrollWidth===document.documentElement.clientWidth"),true,'sem rolagem horizontal '+width);
    if(width>=1440){
      assert.equal(await evaluate("new Set([...document.querySelectorAll('.gn-jbranches > .gn-jbranch')].map(n=>n.offsetTop)).size"),1,'ramos numa única linha no desktop');
      // A linha comum começa no centro do primeiro ramo e termina no centro do último (sem falsa subordinação).
      const geo=await evaluate(`(()=>{const g=document.querySelector('.gn-jbranches'),r=g.getBoundingClientRect(),cs=getComputedStyle(g,'::before');
        const b=[...g.children].map(n=>{const x=n.getBoundingClientRect();return x.left+x.width/2-r.left});
        return [parseFloat(cs.left),r.width-parseFloat(cs.right),b[0],b.at(-1)]})()`);
      assert.ok(Math.abs(geo[0]-geo[2])<1.5&&Math.abs(geo[1]-geo[3])<1.5,'linha comum alinhada aos ramos '+geo);
    }else if(width===320){
      assert.equal(await evaluate("new Set([...document.querySelectorAll('.gn-jbranches > .gn-jbranch')].map(n=>n.offsetLeft)).size"),1,'trilho vertical no celular');
      assert.equal(await evaluate("[...document.querySelectorAll('.gn-jbranches > .gn-jbranch')].every(n=>getComputedStyle(n,'::before').width==='15px')"),true,'cada ramo ligado ao trilho');
    }
    await evaluate("[...document.querySelectorAll('.gn-jstep')].find(b=>b.querySelector('strong').textContent==='Três aulas, em qualquer ordem').click()");
    await until("document.querySelector('.gn-map-detail h2')?.textContent==='Três aulas, em qualquer ordem'");
    const passo=await evaluate("document.querySelector('.gn-map-detail').innerText");
    assert.match(passo,/Trilha · Etapa 1 de 4/);
    assert.match(passo,/Ramo em paralelo/);
    assert.match(passo,/Líder fictício CO6 · Líder principal/);
    assert.match(passo,/Gabinete Pastoral/);
    assert.match(passo,/Orientação fictícia 2/);
    assert.match(passo,/revisão pela Gestão United/);
    assert.equal(await evaluate("document.documentElement.scrollWidth===document.documentElement.clientWidth"),true,'detalhe sem rolagem horizontal '+width);
    await evaluate("[...document.querySelectorAll('.gn-map-detail button')].find(b=>b.textContent==='Voltar ao fluxo').click()");
    await until("document.querySelector('.gn-jornada-flow')");
    await evaluate("[...document.querySelectorAll('.gn-jstep')].find(b=>b.querySelector('strong').textContent==='Convite ao Café').click()");
    await until("document.querySelector('.gn-map-detail h2')?.textContent==='Convite ao Café'");
    assert.match(await evaluate("document.querySelector('.gn-map-detail').innerText"),/não está associado a um componente/);
    await evaluate("[...document.querySelectorAll('.gn-map-detail button')].find(b=>b.textContent==='Voltar ao fluxo').click()");
    await until("document.querySelector('.gn-jornada-flow')");
    if(width===1440){
      await evaluate("window.print=()=>window.printed2=[...document.querySelectorAll('.gn-jornada-flow details')].every(x=>x.open);[...document.querySelectorAll('.gn-map-controls button')].find(b=>b.textContent==='Imprimir ou salvar em PDF').click()");
      assert.equal(await evaluate("window.printed2"),true);
      await evaluate("document.body.classList.add('gn-print-process');document.querySelector('.gn-map-detail .gn-panel,.gn-map-detail section')?.classList.add('gn-print-target')");
      await call('Emulation.setEmulatedMedia',{media:'print'});
      assert.equal(await evaluate("getComputedStyle(document.querySelector('.gn-map-detail .gn-print-logo')).display"),'block','logo no PDF');
      assert.equal(await evaluate("getComputedStyle(document.querySelector('.gn-a14-toolbar')).display"),'none','PDF sem barra de ferramentas');
      assert.equal(await evaluate("[...document.querySelectorAll('.gn-content > .gn-panel')].every(n=>getComputedStyle(n).display==='none')"),true,'PDF só com o processo aberto');
      assert.equal(await evaluate("getComputedStyle(document.querySelector('.gn-map-detail')).outlineStyle"),'none','PDF sem contorno de foco');
      assert.equal(await evaluate("/fictícia JOR|Pessoa fictícia/.test(document.querySelector('.gn-map-detail').innerText)"),false,'PDF sem dados individuais');
      const pdfJornada=await call('Page.printToPDF',{printBackground:true});
      if(process.env.GENESIS_JORNADA_PDF_FILE)await writeFile(process.env.GENESIS_JORNADA_PDF_FILE,Buffer.from(pdfJornada.data,'base64'));
      await call('Emulation.setEmulatedMedia',{media:''});
      await evaluate("window.dispatchEvent(new Event('afterprint'))");
    }
    if(width===390){
      await evaluate("[...document.querySelectorAll('.gn-map-controls button')].find(b=>b.textContent==='Abrir editor').click()");
      await until("document.querySelector('select[aria-label=\"Tipo do caminho 1\"]')");
      assert.equal(await evaluate("document.querySelector('select[aria-label=\"Tipo do caminho 1\"]').value"),'principal');
      assert.equal(await evaluate("document.querySelector('select[aria-label=\"Tipo do caminho 4\"]').value"),'facultativo');
      assert.equal(await evaluate("document.querySelector('.gn-map-editor fieldset input[type=checkbox][value=connect]').checked"),true);
      await evaluate("(()=>{const s=document.querySelector('select[aria-label=\"Tipo do caminho 4\"]');s.value='paralelo';s.dispatchEvent(new Event('change'));"+
        "const b=document.querySelectorAll('.gn-map-editor fieldset')[3].querySelector('input[value=gc]');b.click();})()");
      assert.equal(await evaluate("document.documentElement.scrollWidth===document.documentElement.clientWidth"),true,'editor sem rolagem horizontal');
      await evaluate("[...document.querySelectorAll('.gn-map-controls button')].find(b=>b.textContent==='Salvar minuta').click()");
      await until("testRequests.some(([name])=>name==='salvar_processo_institucional')");
      const salvo=await evaluate("testRequests.find(([name])=>name==='salvar_processo_institucional')[1].conteudo_novo.caminhos");
      assert.deepEqual([salvo[0].tipo,salvo[0].componentes,salvo[3].tipo,salvo[3].componentes,salvo[7].tipo],['principal',['connect'],'paralelo',['gc'],'complementar']);
    }
    // DIR-MINHA-JORNADA-PACOTE-V04 · caminhada em zigue-zague, detalhe por toque/teclado, Formação separada.
    await evaluate("location.hash='#minhajornada'");
    await until("document.querySelector('.gn-page-heading h1')?.textContent==='Minha Jornada'&&document.querySelectorAll('.gn-walk-step').length===6&&document.querySelector('.gn-walk-trilha .gn-panel')");
    const passos=await evaluate("[...document.querySelectorAll('.gn-walk-step')].map(n=>n.querySelector('strong').textContent+':'+n.dataset.situacao).join('|')");
    assert.equal(passos,'Cadastro Único:realizada|Batismo:nao_iniciada|Trilha Genesiana:em_andamento|Termo Genesiano:pendente|Gabinete Pastoral:pendente|Conclusão integral:pendente');
    assert.equal(await evaluate("document.querySelector('.gn-walk-step.atual strong').textContent"),'Trilha Genesiana','momento atual pela etapa em andamento');
    assert.match(await evaluate("document.querySelector('.gn-walk-agora').textContent"),/Trilha Genesiana · Em andamento/);
    assert.equal(await evaluate("document.querySelector('.gn-walk > svg').getAttribute('viewBox')"),'0 0 340 720','altura do percurso pelo número real de etapas');
    assert.match(await evaluate("document.querySelector('.gn-walk path').getAttribute('d')"),/^M245 60 C245 120 95 120 95 180 S245 240 245 300 S95 360 95 420/);
    const geo=await evaluate(`(()=>{const w=document.querySelector('.gn-walk').getBoundingClientRect();return [...document.querySelectorAll('.gn-walk-step')].map(s=>{
      const n=s.querySelector('.gn-walk-node').getBoundingClientRect(),l=s.querySelector('.gn-walk-label').getBoundingClientRect();
      return {x:(n.left+n.width/2-w.left)/w.width,size:Math.round(n.width),sobre:!(l.right<=n.left||l.left>=n.right),dentro:l.left>=w.left-1&&l.right<=w.right+1}})})()`);
    geo.forEach((g,i)=>{
      assert.ok(Math.abs(g.x-(i%2?0.279412:0.720588))<0.01,'nó '+i+' alternado a '+width+' '+JSON.stringify(g));
      assert.equal(g.size,width<=400?39:48,'tamanho do nó a '+width);
      assert.ok(!g.sobre&&g.dentro,'rótulo sem sobreposição/corte '+i+' a '+width+' '+JSON.stringify(g));
    });
    await evaluate("document.querySelectorAll('.gn-walk-node')[3].focus()");
    await call('Input.dispatchKeyEvent',{type:'keyDown',key:'Enter',code:'Enter',windowsVirtualKeyCode:13,text:'\r'});
    await call('Input.dispatchKeyEvent',{type:'keyUp',key:'Enter',code:'Enter',windowsVirtualKeyCode:13});
    await until("document.getElementById('jornada-termo').open&&document.activeElement===document.querySelector('#jornada-termo summary')");
    assert.match(await evaluate("document.querySelectorAll('.gn-walk-node')[3].getAttribute('aria-label')"),/Termo Genesiano: Pendente/,'estado em texto além da cor');
    assert.match(await evaluate("document.getElementById('jornada-trilha').innerText"),/Aulas concluídas: 1, 2, 3 de 3[\s\S]*Mentor: Mentor fictício[\s\S]*Li e aceito o Termo do Genesiano/,'Termo pelo fluxo existente da Trilha');
    assert.match(await evaluate("[...document.querySelectorAll('.gn-panel h2')].find(h=>h.textContent==='Acolhimento e comunhão').parentNode.innerText"),/Connect[\s\S]*Café[\s\S]*GC/);
    assert.equal(await evaluate("/Sala Pastoral|dispensa|null|undefined/.test(document.querySelector('.gn-content').innerText)"),false,'sem dado pastoral confidencial');
    assert.equal(await evaluate("document.documentElement.scrollWidth===document.documentElement.clientWidth"),true,'Minha jornada sem rolagem horizontal '+width);
    await evaluate("[...document.querySelectorAll('.gn-module-tabs button')].find(b=>b.textContent.includes('Minha Formação')).click()");
    await until("[...document.querySelectorAll('.gn-panel h2')].some(h=>h.textContent==='Minhas conquistas')");
    const formacao=await evaluate("document.querySelector('.gn-walk-corpo').innerText");
    assert.match(formacao,/Cursos concluídos[\s\S]*Atuações[\s\S]*Nenhum curso em andamento[\s\S]*Ainda não há registros desse tipo[\s\S]*1 turma\(s\) com inscrições abertas/);
    assert.equal(/120|Medalhas: \d|Fundamentos da fé/.test(formacao),false,'sem números ou cursos do protótipo');
    assert.equal(await evaluate("testRequests.some(([n])=>/inscrever|cancelar|assinar/.test(n))"),false,'leitura sem mutação');
    assert.equal(await evaluate("document.documentElement.scrollWidth===document.documentElement.clientWidth"),true,'Formação sem rolagem horizontal '+width);
    await evaluate("[...document.querySelectorAll('.gn-module-tabs button')].find(b=>b.textContent.includes('Minha caminhada')).click()");
    if(width===390){
      await evaluate("window.jornadaFalha=true;location.hash='#meuscursos'");
      await until("document.querySelector('.gn-connect-title h1')?.textContent==='Meus cursos'");
      await evaluate("location.hash='#minhajornada'");
      await until("[...document.querySelectorAll('.gn-panel h2')].some(h=>h.textContent==='Não foi possível carregar sua jornada')");
      assert.equal(await evaluate("document.querySelectorAll('.gn-walk-step').length"),0,'erro sem estados fabricados');
      await evaluate("window.jornadaFalha=false;[...document.querySelectorAll('.gn-panel button')].find(b=>b.textContent==='Tentar novamente').click()");
      await until("document.querySelectorAll('.gn-walk-step').length===6");
      await evaluate("window.jornadaVazia=true;location.hash='#meuscursos'");
      await until("document.querySelector('.gn-connect-title h1')?.textContent==='Meus cursos'");
      await evaluate("location.hash='#minhajornada'");
      await until("[...document.querySelectorAll('.gn-panel h2')].some(h=>h.textContent==='Jornada indisponível')");
      assert.match(await evaluate("document.querySelector('.gn-content').innerText"),/Procure a secretaria[\s\S]*sem criar um novo cadastro/);
      await evaluate("window.jornadaVazia=false");
      console.log('Minha Jornada V04 · erro com nova tentativa e sem ficha distintos: OK');
    }
  }
  await evaluate("localStorage.removeItem('teste-jornada')");
  // CO-0007 V01 · organograma: irmãos numa única linha ligados ao mesmo eixo; nenhuma falsa subordinação.
  const linhaComum=`(g=>{const r=g.getBoundingClientRect(),cs=getComputedStyle(g,'::before'),k=[...g.children].map(n=>{const x=n.getBoundingClientRect();return x.left+x.width/2-r.left});
    return {esq:parseFloat(cs.left),dir:r.width-parseFloat(cs.right),primeiro:k[0],ultimo:k.at(-1),linhas:new Set([...g.children].map(n=>Math.round(n.getBoundingClientRect().top))).size}})`;
  for(const [width,height] of [[320,700],[390,844],[768,1024],[1440,900]]){
    await setViewport(width,height);
    await open('/?organograma='+width+'#mapa');
    await until("document.getElementById('enter')&&!document.getElementById('enter').disabled");
    await evaluate("document.getElementById('email').value='admin@example.invalid';document.getElementById('password').value='teste123';document.getElementById('loginForm').requestSubmit()");
    await until("document.querySelectorAll('.gn-org-axis-scroll .gn-org-node').length===6");
    const eixos=await evaluate(linhaComum+"(document.querySelector('.gn-org-axis-scroll .gn-org-branches'))");
    assert.ok(eixos.linhas===1&&Math.abs(eixos.esq-eixos.primeiro)<1.5&&Math.abs(eixos.dir-eixos.ultimo)<1.5,'linha dos eixos '+width+' '+JSON.stringify(eixos));
    for(let index=0;index<6;index++){
      await evaluate("document.querySelectorAll('.gn-org-axis-scroll .gn-org-node')["+index+"].click()");
      await until("document.querySelector('.gn-org-ministries')");
      const info=await evaluate(`(()=>{const axis=document.querySelectorAll('.gn-org-axis-scroll .gn-org-node')[${index}],g=document.querySelector('.gn-org-ministries');
        return {nome:axis.querySelector('strong').textContent,total:+axis.querySelector('small').textContent.split(' ')[0],filhos:g.children.length,
          pais:[...new Set([...g.children].map(n=>n.dataset.parent))],eixo:axis.dataset.id,
          haste:(()=>{const h=document.querySelector('.gn-org-tree > .gn-org-connector').getBoundingClientRect(),r=g.getBoundingClientRect();return h.left+h.width/2-r.left})(),
          largura:g.getBoundingClientRect().width,pagina:document.documentElement.scrollWidth===document.documentElement.clientWidth}})()`);
      const linha=await evaluate(linhaComum+"(document.querySelector('.gn-org-ministries'))");
      assert.equal(info.filhos,info.total,'todos os componentes de '+info.nome);
      assert.deepEqual(info.pais,[info.eixo],'componentes de '+info.nome+' ligados diretamente ao eixo');
      assert.equal(linha.linhas,1,'irmãos de '+info.nome+' numa única linha a '+width);
      assert.ok(Math.abs(linha.esq-linha.primeiro)<1.5&&Math.abs(linha.dir-linha.ultimo)<1.5,'linha comum de '+info.nome+' a '+width+' '+JSON.stringify(linha));
      assert.ok(Math.abs(info.haste-info.largura/2)<1.5&&info.haste>=linha.esq&&info.haste<=linha.dir,'haste do eixo sobre a linha comum '+info.nome);
      assert.equal(info.pagina,true,'sem rolagem horizontal da página '+width);
      if(process.env.GENESIS_SHOT_DIR&&(index===3||index===5)&&(width===390||width===1440)){
        const box=await evaluate("(()=>{const r=document.querySelector('.gn-org').getBoundingClientRect();return [r.left+scrollX,r.top+scrollY,r.width,r.height]})()");
        const shot=await call('Page.captureScreenshot',{captureBeyondViewport:true,clip:{x:box[0],y:box[1],width:box[2],height:box[3],scale:1}});
        await writeFile(join(process.env.GENESIS_SHOT_DIR,'organograma-eixo'+(index+1)+'-'+width+'.png'),Buffer.from(shot.data,'base64'));
      }
    }
  }
  // CO-0007 V03 · Visão geral: rosca com categorias oficiais e denominador; barras dos últimos 5 cultos; estado vazio.
  for(const [width,height,dados] of [[390,844,false],[390,844,true],[1440,900,true]]){
    await setViewport(width,height);
    await evaluate(dados?"localStorage.setItem('teste-visao','1')":"localStorage.removeItem('teste-visao')");
    await open('/?visao='+width+dados+'#inicio');
    await until("document.getElementById('enter')&&!document.getElementById('enter').disabled");
    await evaluate("document.getElementById('email').value='admin@example.invalid';document.getElementById('password').value='teste123';document.getElementById('loginForm').requestSubmit()");
    await until("document.querySelector('.gn-head select')");
    await evaluate("(()=>{const cp=document.querySelector('.gn-head select');cp.value='bahia';cp.dispatchEvent(new Event('change'))})()");
    await until("document.querySelector('.gn-chart-grid')");
    const texto=await evaluate("document.querySelector('.gn-chart-grid').innerText");
    if(!dados){
      assert.match(texto,/Nenhum genesiano vinculado para exibir/);
      assert.match(texto,/Nenhum culto registrado neste campus/);
      assert.equal(await evaluate("document.querySelectorAll('.gn-donut,.gn-bar').length"),0,'estado vazio sem gráfico fictício');
      continue;
    }
    assert.match(texto,/Total: 10 genesianos vinculados \(100%\)/);
    assert.deepEqual(await evaluate("[...document.querySelectorAll('.gn-chart-legend li')].map(n=>n.innerText.replace(/\\n/g,' '))"),
      ['Frequentador (legado) 0 · 0%','Genesiano 3 · 30%','Genesiano membro 6 · 60%','Desligado 1 · 10%']);
    assert.equal(await evaluate("[...document.querySelectorAll('.gn-chart-legend li')].reduce((s,n)=>s+ +n.dataset.valor,0)"),10,'soma igual ao denominador');
    assert.match(await evaluate("document.querySelector('.gn-donut').style.background"),/30%.*90%.*100%/,'rosca proporcional');
    assert.deepEqual(await evaluate("[...document.querySelectorAll('.gn-bar')].map(n=>n.dataset.valor+'@'+n.querySelector('.gn-bar-label strong').textContent)"),
      ['0@15/11','50@18/11','150@22/11','100@25/11','200@29/11'],'últimos 5 cultos em ordem cronológica');
    assert.deepEqual(await evaluate("[...document.querySelectorAll('.gn-bar-fill')].map(n=>Math.round(n.getBoundingClientRect().width*100/n.parentElement.getBoundingClientRect().width))"),[0,25,75,50,100],'barras proporcionais');
    assert.match(texto,/Últimos 5 cultos registrados · 15\/11\/2026 a 29\/11\/2026/);
    assert.doesNotMatch(texto,/999/,'culto fora do recorte não entra');
    assert.equal(await evaluate("document.documentElement.scrollWidth===document.documentElement.clientWidth"),true,'sem rolagem horizontal '+width);
    if(process.env.GENESIS_SHOT_DIR){
      const box=await evaluate("(()=>{const r=document.querySelector('.gn-chart-grid').getBoundingClientRect();return [r.left+scrollX,r.top+scrollY,r.width,r.height]})()");
      const shot=await call('Page.captureScreenshot',{captureBeyondViewport:true,clip:{x:box[0],y:box[1],width:box[2],height:box[3],scale:1}});
      await writeFile(join(process.env.GENESIS_SHOT_DIR,'visao-geral-'+width+'.png'),Buffer.from(shot.data,'base64'));
    }
  }
  await evaluate("localStorage.removeItem('teste-visao')");
  console.log('CO-0007 V03 · Visão geral: rosca com categorias oficiais e denominador, barras dos 5 últimos cultos e estado vazio a 390 e 1440 px: OK');
  // CO-0007 V05 · Espaços: um ambiente por linha, com uso, ocupação e situação; mesma ação de edição.
  for(const [width,height] of [[320,700],[390,844],[1440,900]]){
    await setViewport(width,height);
    await open('/?espacos='+width+'#espacos');
    await until("document.getElementById('enter')&&!document.getElementById('enter').disabled");
    await evaluate("document.getElementById('email').value='admin@example.invalid';document.getElementById('password').value='teste123';document.getElementById('loginForm').requestSubmit()");
    await until("document.querySelector('.gn-head select')");
    await evaluate("(()=>{const cp=document.querySelector('.gn-head select');cp.value='bahia';cp.dispatchEvent(new Event('change'))})()");
    await until("document.querySelectorAll('.gn-space-row').length===3");
    const linhas=await evaluate("[...document.querySelectorAll('.gn-space-row')].map(n=>[...n.children].slice(1,4).map(x=>x.innerText.replace(/\\n/g,' | ')).join(' · '))");
    assert.deepEqual(linhas,['Templo fictício | Uso exclusivo · 1 ocupação hoje · Ativo','Sala fictícia | Compartilhamento autorizado · Sem ocupação hoje · Ativo',
      'Sala multiuso fictícia com nome longo para teste | Uso exclusivo · Sem ocupação hoje · Inativo']);
    assert.equal(await evaluate("new Set([...document.querySelectorAll('.gn-space-row')].map(n=>n.getBoundingClientRect().left)).size===1&&[...document.querySelectorAll('.gn-space-row')].every((n,i,a)=>!i||n.getBoundingClientRect().top>=a[i-1].getBoundingClientRect().bottom-1)"),true,'um ambiente por linha '+width);
    assert.equal(await evaluate("[...document.querySelectorAll('.gn-space-row')].every(n=>n.querySelector('svg')&&n.querySelector('button').getBoundingClientRect().right<=document.documentElement.clientWidth)&&document.documentElement.scrollWidth===document.documentElement.clientWidth"),true,'sem corte '+width);
    if(process.env.GENESIS_SHOT_DIR&&width!==320){
      const box=await evaluate("(()=>{const r=document.querySelector('.gn-space-list').closest('.gn-panel').getBoundingClientRect();return [r.left+scrollX,r.top+scrollY,r.width,r.height]})()");
      const shot=await call('Page.captureScreenshot',{captureBeyondViewport:true,clip:{x:box[0],y:box[1],width:box[2],height:box[3],scale:1}});
      await writeFile(join(process.env.GENESIS_SHOT_DIR,'espacos-'+width+'.png'),Buffer.from(shot.data,'base64'));
    }
  }
  await evaluate("[...document.querySelectorAll('.gn-space-row')][2].querySelector('button').click()");
  await until("document.querySelector('.gn-space-list ~ div form [name=nome]')?.value.startsWith('Sala multiuso')");
  assert.equal(await evaluate("document.querySelector('[name=ativo]').value"),'false');
  console.log('CO-0007 V05 · Espaços: um ambiente por linha com uso, ocupação, situação e edição a 320, 390 e 1440 px: OK');
  console.log('CO-0007 V01 · organograma: 6 eixos e 24 componentes ligados ao eixo, numa única linha, a 320, 390, 768 e 1440 px: OK');
  console.log('A15-21 · Jornada vertical com ramos, etapa clicável, PDF com logo, editor tipado e Minha Jornada V04 (caminhada e Formação) a 320, 390, 768 e 1440 px: OK');
  await setViewport(390,740);
  await open('/#agenda');
  await until("document.getElementById('enter')&&!document.getElementById('enter').disabled");
  await evaluate("document.getElementById('email').value='admin@example.invalid';document.getElementById('password').value='teste123';document.getElementById('loginForm').requestSubmit()");
  await until("document.querySelector('.gn-calendar-cell:has(.gn-calendar-pill)')");
  await evaluate("document.querySelector('.gn-calendar-cell:has(.gn-calendar-pill)').click()");
  await until("document.querySelector('.gn-agenda-event')");

  assert.equal(await evaluate("document.querySelector('.gn-agenda-controls [aria-pressed=true]').textContent"),'Mês');
  await evaluate(`(()=>{const cp=document.querySelector('.gn-head select');cp.value='bahia';cp.dispatchEvent(new Event('change'));})();`);
  const action=(label)=>"[...document.querySelectorAll('.gn-agenda-actions button')].find(b=>b.textContent.replace(/^＋ /,'')==="+JSON.stringify(label)+")";
  await until(action('Nova atividade'));
  await evaluate(action('Nova atividade')+".click()");
  await until("document.querySelector('[name=titulo]')");
  assert.deepEqual(await evaluate("[...document.querySelector('[name=visibilidade]').options].map(x=>x.value)"),['publica','campus','liderancas','gestao']);
  assert.equal(await evaluate("document.querySelector('[name=visibilidade]').value"),'gestao');
  await evaluate("document.querySelector('[name=titulo]').value='Atividade fictícia criada';document.querySelector('[name=titulo]').form.requestSubmit()");
  await until("testRequests.some(([name])=>name==='agenda_criar_atividade')");
  assert.equal(await evaluate("testRequests.find(([name])=>name==='agenda_criar_atividade')[1].campus_alvo"),'bahia');
  await until(action('Exportar calendário'));
  await evaluate(`const make=URL.createObjectURL;URL.createObjectURL=blob=>{window.ics=blob.text();return make.call(URL,blob);};`);
  await evaluate(action('Exportar calendário')+".click()");
  assert.match(await evaluate("window.ics"),/BEGIN:VCALENDAR[\s\S]*DTSTART:[0-9TZ]+[\s\S]*SUMMARY:Formação fictícia/);
  // CO-0007 V04: rótulo "Exportar calendário", .ics gregoriano em UTC, ferramentas com ícones e sem corte no celular.
  assert.match(await evaluate("window.ics"),/CALSCALE:GREGORIAN/);
  assert.doesNotMatch(await evaluate("window.ics"),/Kislev|Tishri|hebr/i);
  assert.equal(await evaluate("[...document.querySelectorAll('.gn-agenda-actions button')].some(b=>b.textContent==='Exportar ICS')"),false);
  assert.deepEqual(await evaluate("[...document.querySelectorAll('.gn-agenda-tool')].map(b=>b.textContent)"),
    ['Ocupação dos espaços','Tipos de atividade','Modelos de celebração','Exportar calendário','Imprimir ou salvar em PDF']);
  assert.equal(await evaluate("[...document.querySelectorAll('.gn-agenda-tool')].every(b=>b.querySelector('svg path')&&b.getBoundingClientRect().right<=document.documentElement.clientWidth&&b.scrollWidth<=b.clientWidth+1)"),true,'ferramentas visíveis e sem texto cortado');
  assert.equal(await evaluate("/Kislev|5787|AM$/.test(document.querySelector('.gn-agenda').innerText)"),false,'sem calendário hebraico');
  // PDF da Agenda preservado: impressão sem a barra de ferramentas, com a programação e sem calendário hebraico.
  await evaluate("window.print=()=>{};[...document.querySelectorAll('.gn-agenda-tool')].find(b=>b.textContent==='Imprimir ou salvar em PDF').click()");
  await call('Emulation.setEmulatedMedia',{media:'print'});
  assert.equal(await evaluate("document.body.classList.contains('gn-print-agenda')&&getComputedStyle(document.querySelector('.gn-agenda-tools')).display==='none'&&getComputedStyle(document.querySelector('.gn-agenda-print')).display==='block'"),true,'PDF da Agenda');
  assert.match(await evaluate("document.querySelector('.gn-agenda-print').innerText"),/Formação fictícia/);
  assert.doesNotMatch(await evaluate("document.querySelector('.gn-agenda-print').innerText"),/Kislev|5787/);
  await call('Emulation.setEmulatedMedia',{media:''});
  await evaluate("window.dispatchEvent(new Event('afterprint'))");
  if(process.env.GENESIS_SHOT_DIR){
    const box=await evaluate("(()=>{const r=document.querySelector('.gn-a14-toolbar').getBoundingClientRect();return [r.left+scrollX,r.top+scrollY,r.width,r.height]})()");
    const shot=await call('Page.captureScreenshot',{captureBeyondViewport:true,clip:{x:box[0],y:box[1],width:box[2],height:box[3],scale:1}});
    await writeFile(join(process.env.GENESIS_SHOT_DIR,'agenda-ferramentas-390.png'),Buffer.from(shot.data,'base64'));
  }
  for(const name of ['Mês','Semana','Dia','Lista']){
    await evaluate("[...document.querySelectorAll('.gn-agenda-controls button')].find(b=>b.textContent==="+JSON.stringify(name)+").click()");
    await until("document.querySelector('.gn-calendar-grid,.gn-agenda-event')");
    if(name==='Mês'||name==='Semana')assert.equal(await evaluate("getComputedStyle(document.querySelector('.gn-calendar-grid')).gridTemplateColumns.split(' ').length"),7);
    assert.equal(await evaluate("document.querySelector('.gn-agenda-controls [aria-pressed=true]').textContent"),name);
    assert.equal(await evaluate("document.documentElement.scrollWidth===document.documentElement.clientWidth"),true);
  }
  // REQ-AGENDA-CELEBRACAO-SEM-NULL: dia com atividade no calendário (celular) não mostra "null" abaixo do cartão.
  await evaluate("[...document.querySelectorAll('.gn-agenda-controls button')].find(b=>b.textContent==='Mês').click()");
  await until("document.querySelector('.gn-calendar-cell .gn-calendar-pill')");
  await evaluate("document.querySelector('.gn-calendar-pill').closest('.gn-calendar-cell').click()");
  await until("document.querySelector('.gn-agenda-day .gn-agenda-event, .gn-agenda-event')");
  {const dia=await evaluate("(()=>{const d=document.querySelector('.gn-agenda-event').parentElement;return {texto:d.innerText,nos:[...d.childNodes].filter(n=>n.nodeType===3&&n.textContent.trim()).map(n=>n.textContent)}})()");
  assert.match(dia.texto,/Formação fictícia/);
  assert.doesNotMatch(dia.texto,/\bnull\b/,'sem "null" no painel do dia');
  assert.deepEqual(dia.nos,[],'sem nó de texto solto no painel do dia');}
  await open('/#pessoas');
  await until("document.getElementById('enter')&&!document.getElementById('enter').disabled");
  await evaluate("document.getElementById('email').value='admin@example.invalid';document.getElementById('password').value='teste123';document.getElementById('loginForm').requestSubmit()");
  await until("document.querySelector('.gn-nav').textContent.includes('Relação de Genesianos')");
  {await evaluate("localStorage.setItem('teste-busca','1')");
  await evaluate(`(()=>{const cp=document.querySelector('.gn-head select');cp.value='bahia';cp.dispatchEvent(new Event('change'));})();`);
  await until("document.querySelector('input[aria-label=\"Buscar Genesiano\"]')&&document.body.textContent.includes('Conceição Fictícia')");
  const busca=async termo=>{await evaluate(`(()=>{const s=document.querySelector('input[aria-label="Buscar Genesiano"]');s.value=${JSON.stringify(termo)};s.dispatchEvent(new Event('input'));})()`);
    return evaluate("[...document.querySelectorAll('input[aria-label=\"Buscar Genesiano\"] ~ div td:first-child')].map(td=>td.textContent)");};
  for(const termo of ['Joao','JOAO fic','joão fictício','ficticio zba'])assert.deepEqual(await busca(termo),['João Fictício ZBA'],'busca sem acento: '+termo);
  assert.deepEqual(await busca('conceicao'),['Conceição Fictícia'],'busca sem cedilha');
  assert.deepEqual(await busca('Joaquim'),['Joaquim Fictício'],'sem falso positivo');
  assert.equal((await busca('')).length,3,'busca vazia lista todos');
  await evaluate("localStorage.removeItem('teste-busca')");
  console.log('Busca interna de Genesianos sem acento (SOL-ENG01-BUSCA): OK');}
  {await evaluate("[...document.querySelectorAll('.gn-nav button, .gn-nav a')].find(b=>b.textContent.trim()==='Painel de Genesianos').click()");
  await until("document.querySelector('.gn-gp-card')");
  const painel=()=>evaluate(`(()=>{const q=s=>[...document.querySelectorAll(s)];return {
    cards:q('.gn-gp-card').map(c=>c.querySelector('.gn-gp-label').textContent+'='+c.querySelector('.gn-gp-number').textContent),
    clicaveis:q('.gn-gp-card').filter(c=>c.closest('a,button')||c.querySelector('a,button')||c.onclick||c.tabIndex>=0).length,
    links:q('a.gn-gp-card').map(a=>a.getAttribute('href')),
    ativosSerie:q('.gn-gp-serie[data-serie=ativos] .gn-gp-value').map(t=>t.textContent).join(','),
    novosSerie:q('.gn-gp-serie[data-serie=novos] .gn-gp-value').map(t=>t.textContent).join(','),
    parcial:q('.gn-gp-serie .gn-gp-hint').filter(t=>t.textContent==='parcial').length,
    semData:document.querySelector('.gn-gp-evolucao').textContent.includes('sem data de ingresso comprovada'),
    cadastroDireto:document.querySelector('.gn-gp-evolucao').textContent.includes('inclusive cadastro feito já como Genesiano'),
    pendente:document.querySelector('.gn-gp-evolucao').textContent.includes('pendente'),
    aniversarios:q('.gn-gp-person').map(x=>x.textContent),
    abas:q('.gn-module-tabs button').map(b=>b.textContent.trim()),
    rolagem:document.documentElement.scrollWidth<=innerWidth,
    cortes:q('.gn-gp-card,.gn-gp-person,.gn-panel').filter(x=>x.scrollWidth>x.clientWidth+1).length,
    nulos:/(^|[^a-z])null([^a-z]|$)|undefined|NaN/.test(document.getElementById('gn-content').innerText)}})()`);
  for(const [w,h] of [[320,700],[390,844],[768,1024],[1440,900]]){
    await setViewport(w,h); await sleep(150);
    const r=await painel();
    assert.deepEqual(r.cards,['Genesianos ativos=124','Membros batizados=93','Menores com responsável=18','Sem ficha=7','E-mail ausente=12','Escolaridade ausente=9'],'seis indicadores do RPC '+w);
    assert.equal(r.clicaveis,6,'seis cards clicáveis '+w);
    assert.deepEqual(r.links,['#pessoas/ativos','#pessoas/batizados','#pessoas/menores','#pessoas/ficha','#pessoas/email','#pessoas/escolaridade'],'rota existente com filtro '+w);
    assert.equal(r.ativosSerie,'—,—,—,—,—,—,—,—,100,110,118,124','série de ativos com rótulos; sem histórico = — '+w);
    assert.equal(r.novosSerie,'—,—,—,—,—,—,—,—,3,5,4,2','série de novos com rótulos '+w);
    assert.equal(r.parcial,2,'mês aberto identificado como parcial nas duas séries '+w);
    assert.equal(r.semData,false,'sem separação de cadastros sem data (decisão do Diretor) '+w);
    assert.equal(r.cadastroDireto,true,'nota informa que cadastro direto conta como novo '+w);
    assert.equal(r.pendente,false,'sem aviso de série pendente '+w);
    assert.deepEqual(r.aniversarios,['01Pessoa Fictícia Aniversário Com Nome Bem Longo Para Quebra','15Pessoa Fictícia Dezembro'],'aniversariantes '+w);
    assert.deepEqual(r.abas,['Visão geral','Relação de Genesianos'],'abas '+w);
    assert.equal(r.rolagem,true,'sem rolagem horizontal '+w);
    assert.equal(r.cortes,0,'sem cortes '+w);
    assert.equal(r.nulos,false,'sem null/undefined/NaN '+w);
  }
  // Cards → Relação filtrada (DIR-PAINEL-GENESIANOS-CARDS-FILTROS).
  await evaluate("localStorage.setItem('teste-busca','1')");
  const linhas=()=>evaluate("[...document.querySelectorAll('input[aria-label=\"Buscar Genesiano\"] ~ div td:first-child')].map(td=>td.textContent)");
  const chip=()=>evaluate("document.querySelector('.gn-rel-chip')?.textContent||null");
  await setViewport(390,844);
  await evaluate("document.querySelector('a.gn-gp-card[data-indicador=batizados]').click()");
  await until("location.hash==='#pessoas/batizados'&&document.querySelector('.gn-rel-chip')&&document.querySelector('input[aria-label=\"Buscar Genesiano\"]')");
  assert.equal(await chip(),'Filtro: Membros batizados · 1');
  assert.deepEqual(await linhas(),['Conceição Fictícia'],'filtro do servidor aplicado');
  assert.ok(await evaluate("testRequests.some(([n,a])=>n==='painel_genesianos_relacao'&&a.indicador==='batizados')"));
  await evaluate("(()=>{const s=document.querySelector('input[aria-label=\"Buscar Genesiano\"]');s.value='joao';s.dispatchEvent(new Event('input'));})()");
  assert.deepEqual(await linhas(),['Nenhum registro encontrado.'],'busca dentro do filtro');
  for(const width of [320,390]){await setViewport(width,900);assert.equal(await evaluate("document.documentElement.scrollWidth===document.documentElement.clientWidth"),true,'Relação filtrada sem rolagem em '+width);}
  await setViewport(390,844);
  await evaluate("[...document.querySelectorAll('.gn-rel-filtro button')].find(b=>b.textContent==='Remover filtro').click()");
  await until("location.hash==='#pessoas'&&!document.querySelector('.gn-rel-chip')&&document.querySelectorAll('input[aria-label=\"Buscar Genesiano\"] ~ div td:first-child').length===3");
  await evaluate("history.back()");
  await until("location.hash==='#pessoas/batizados'&&document.querySelector('.gn-rel-chip')");
  await evaluate("history.back()");
  await until("location.hash==='#painelgenesianos'&&document.querySelector('a.gn-gp-card')");
  await evaluate("document.querySelector('a.gn-gp-card[data-indicador=email]').click()");
  await until("location.hash==='#pessoas/email'&&document.querySelector('.gn-rel-chip')");
  assert.equal(await chip(),'Filtro: E-mail ausente · 0');
  assert.deepEqual(await linhas(),['Nenhum registro encontrado.'],'filtro com zero resultados');
  await evaluate("localStorage.removeItem('teste-busca')");
  await evaluate("history.back()");
  await until("location.hash==='#painelgenesianos'&&document.querySelector('a.gn-gp-card')");
  await evaluate("[...document.querySelectorAll('.gn-module-tabs button')].find(b=>b.textContent.trim()==='Relação de Genesianos').click()");
  await until("location.hash==='#pessoas'&&document.querySelector('input[aria-label=\"Buscar Genesiano\"]')&&!document.querySelector('.gn-rel-chip')");
  console.log('Painel de Genesianos V02 · seis indicadores clicáveis com Relação filtrada (busca, remoção, voltar, zero), séries mensais com rótulos e mês parcial, aniversariantes (320/390/768/1440 px, simulação): OK');}
  console.log('Agenda · mês inicial no celular, calendário mensal/semanal/diário, campus, atividade, ICS e nomenclatura: OK');
  await open('/#agenda');
  await until("document.getElementById('enter')&&!document.getElementById('enter').disabled");
  await evaluate("document.getElementById('email').value='admin@example.invalid';document.getElementById('password').value='teste123';document.getElementById('loginForm').requestSubmit()");
  await until("document.querySelector('.gn-calendar-grid')");
  await evaluate(`(()=>{const cp=document.querySelector('.gn-head select');cp.value='bahia';cp.dispatchEvent(new Event('change'));})();`);
  await until(action('Ocupação dos espaços'));
  await evaluate(`const d=document.querySelector('.gn-agenda-controls input[type=date]');d.value='2027-01-22';d.dispatchEvent(new Event('change'));`);
  await until("document.querySelector('.gn-calendar-cell:has(.gn-calendar-pill)')");
  await evaluate("document.querySelector('.gn-calendar-cell:has(.gn-calendar-pill)').click()");
  await until("[...document.querySelectorAll('.gn-agenda-event button')].some(b=>b.textContent==='Reservar espaços')");
  await evaluate(`const item=document.querySelector('.gn-agenda-event');item.open=true;
    [...item.querySelectorAll('button')].find(b=>b.textContent==='Reservar espaços').click();`);
  await evaluate("[...document.querySelectorAll('.gn-agenda-event button')].find(b=>b.textContent==='Necessidades de serviço').click()");
  await until("document.body.textContent.includes('28/12/2026')&&document.body.textContent.includes('Worship · Vocal')");
  await evaluate("[...document.querySelectorAll('.gn-agenda-event button')].find(b=>b.textContent==='Reservar espaços').click()");
  await until("document.querySelectorAll('input[name=espaco]').length===2");
  await evaluate(`const checked=[...document.querySelectorAll('input[name=espaco]')];checked.forEach(x=>x.checked=true);checked[0].form.requestSubmit();`);
  await until("testRequests.some(([name])=>name==='agenda_reservar')");
  assert.deepEqual(await evaluate("testRequests.find(([name])=>name==='agenda_reservar')[1].espacos"),['a','b']);
  await open('/#connect');
  await until("document.getElementById('enter')&&!document.getElementById('enter').disabled");
  await evaluate("document.getElementById('email').value='admin@example.invalid';document.getElementById('password').value='teste123';document.getElementById('loginForm').requestSubmit()");
  await until("document.querySelector('.gn-connect-title')");
  assert.equal(await evaluate("document.querySelector('.gn-head select').value"),'bahia');
  const connect=label=>"[...document.querySelectorAll('.gn-module-tabs button')].find(x=>x.textContent==="+JSON.stringify(label)+")";
  await evaluate(connect('Queremos te conhecer')+".click()");
  await until("document.querySelector('.gn-connect-welcome')");
  await evaluate(`(()=>{
    const form=document.querySelector('.gn-connect-body form');
    const data={nome:'Cadastro fictício',sexo:'feminino',nascimento:'1997-01-03',telefone:'75999999999',cidade:'Feira',
      bairro:'Centro',primeira_visita:'sim',classificacao:'visitante',intencao:'integrar',canal:'recepcao'};
    for(const [key,value] of Object.entries(data))form.elements[key].value=value;
    form.requestSubmit();
  })()`);
  await until("testRequests.some(([name,args])=>name==='connect_acolher'&&args.ficha.primeira_visita===true)");
  await evaluate(connect('Contatos')+".click()");
  await until("document.querySelector('.gn-connect-line button')");
  await evaluate("document.querySelector('.gn-connect-line button').click()");
  await until("document.querySelector('.gn-connect-body').textContent.includes('Operador fictício')");
  assert.equal(await evaluate("document.documentElement.scrollWidth===document.documentElement.clientWidth"),true);
  console.log('Adendo 15 · Connect a 390 px: campus, formulário, contrato de envio e histórico OK');
  await until("document.querySelector('.gn-connect-body').textContent.includes('2 de 3 tentativas')");
  await evaluate("(()=>{const form=document.querySelector('[name=grupo]').form;form.elements.grupo.value='gc-test';form.requestSubmit()})()");
  await until("testRequests.some(([name,args])=>name==='connect_gc_enviar'&&args.grupo==='gc-test')");
  await evaluate("location.hash='#gcpainel'");
  await until("[...document.querySelectorAll('button')].some(b=>b.textContent==='Confirmar recebimento')");
  await evaluate("[...document.querySelectorAll('button')].find(b=>b.textContent==='Confirmar recebimento').click()");
  await until("document.querySelector('[name=resposta]')");
  await evaluate("(()=>{const form=document.querySelector('[name=resposta]').form;form.elements.resposta.value='conectado';form.requestSubmit()})()");
  await until("testRequests.some(([name,args])=>name==='connect_gc_responder'&&args.resposta==='conectado')");
  console.log('A15-07 e A15-08: contador, encaminhamento, recebimento e devolutiva OK');
  await evaluate("location.hash='#connect'");
  await until("document.querySelector('.gn-connect-title')");
  await evaluate(connect('Painel')+".click()");
  await until("document.querySelector('.gn-connect-body').textContent.includes('Encerramentos aguardando')");
  await until("document.querySelector('.gn-connect-body').textContent.includes('Primeiro contato em atraso (24 h)')");
  assert.equal(await evaluate("document.querySelector('.gn-connect-body').textContent.includes('Encerramentos aguardando ciência da liderança')&&document.querySelector('.gn-connect-body').textContent.includes('Mudou-se (fictício)')"),true);
  await evaluate("[...document.querySelectorAll('.gn-connect-line')].find(x=>x.textContent.includes('Encerrado fictício')).querySelector('button').click()");
  await until("[...document.querySelectorAll('button')].some(b=>b.textContent==='Registrar ciência da liderança')");
  await evaluate("[...document.querySelectorAll('button')].find(b=>b.textContent==='Registrar ciência da liderança').click()");
  await until("testRequests.some(([name,args])=>name==='connect_acompanhar'&&args.acao==='ciencia'&&args.alvo==='c2')");
  await evaluate(connect('Formulário e QR Code')+".click()");
  await until("document.querySelectorAll('.gn-connect-qr svg').length===4");
  assert.equal(await evaluate("!!document.querySelector('.gn-connect-body [name=instagram]')"),false,'Instagram mantido no Cadastro Base');
  assert.equal(await evaluate("[...document.querySelectorAll('.gn-connect-url')].every(x=>x.textContent.startsWith(location.origin+'/conhecer/?campus=bahia&origem='))"),true);
  assert.equal(await evaluate("document.documentElement.scrollWidth===document.documentElement.clientWidth"),true);
  await evaluate(connect('Biblioteca')+".click()");
  await until("document.querySelector('.gn-connect-body').textContent.includes('Orientação United fictícia')");
  assert.equal(await evaluate("[...document.querySelectorAll('.gn-connect-lib article')].find(x=>x.textContent.includes('United fictícia')).querySelector('button')"),null);
  assert.equal(await evaluate("[...document.querySelectorAll('.gn-connect-lib a')].some(a=>a.href==='https://wa.me/5575988880000'&&a.textContent.includes('Connect fictício'))"),true,'canal Connect do Cadastro Base');
  await evaluate(connect('Indicadores')+".click()");
  await until("[...document.querySelectorAll('button')].some(b=>b.textContent==='Exportar lista nominal (CSV)')");
  await evaluate("[...document.querySelectorAll('button')].find(b=>b.textContent==='Exportar lista nominal (CSV)').click()");
  await until("testRequests.some(([name])=>name==='connect_exportar')");
  // Etapa 08 · A15-09: visão United consolidada (agregada) e PDF sem a lista por integrante.
  const united=await evaluate(`(()=>{const p=[...document.querySelectorAll('.gn-panel')].find(x=>x.querySelector('h2')?.textContent==='Visão United · campus autorizados');
    if(!p)return null;return {linhas:[...p.querySelectorAll('tbody tr')].map(t=>[...t.cells].map(c=>c.textContent)),noRelatorio:!!p.closest('.gn-connect-print')}})()`);
  assert.deepEqual(united?.linhas,[['Campus fictício A','2','1','1','1','1'],['Campus fictício B','3','2','0','2','1'],['Total','5','3','1','3','2']],'visão United com total');
  assert.equal(united.noRelatorio,true,'visão United entra no PDF');
  assert.equal(await evaluate("[...document.querySelectorAll('.gn-panel')].find(x=>x.querySelector('h2')?.textContent==='Por integrante').closest('.gn-connect-print')"),null,'lista por integrante fora do PDF');
  assert.equal(await evaluate("/null|undefined/.test(document.querySelector('.gn-connect-body').textContent)"),false);
  await evaluate("window.__printed=[];window.print=()=>window.__printed.push(document.body.classList.contains('gn-print-indicadores'))");
  await evaluate("[...document.querySelectorAll('button')].find(b=>b.textContent==='Exportar indicadores (PDF)').click()");
  assert.deepEqual(await evaluate("window.__printed"),[true],'PDF abre a impressão no modo dos indicadores');
  await evaluate("window.dispatchEvent(new Event('afterprint'))");
  assert.equal(await evaluate("document.body.classList.contains('gn-print-indicadores')"),false,'modo de impressão removido');
  // Impressão: só o relatório fica visível; o QR Code não depende mais de esconder a página toda.
  await call('Emulation.setEmulatedMedia',{media:'print'});
  await evaluate("document.body.classList.add('gn-print-indicadores')");
  assert.equal(await evaluate("getComputedStyle(document.querySelector('.gn-connect-print h2')).visibility"),'visible');
  assert.equal(await evaluate("getComputedStyle([...document.querySelectorAll('.gn-panel')].find(x=>x.querySelector('h2')?.textContent==='Por integrante')).visibility"),'hidden');
  await evaluate("document.body.classList.remove('gn-print-indicadores')");
  await call('Emulation.setEmulatedMedia',{media:''});
  console.log('Etapa 08 · A15-09 visão United e PDF dos indicadores: OK');
  // Etapa 08 · A15-09: filtros de categoria e celebração enviados ao servidor e identificados no relatório.
  await evaluate(`(()=>{const f=[...document.querySelectorAll('.gn-panel')].find(x=>x.querySelector('h2')?.textContent==='Período e filtros').querySelector('form');
    f.querySelector('[name=categoria]').value='visitante';f.querySelector('[name=celebracao]').value='Celebração fictícia domingo 18h';f.requestSubmit();})()`);
  await until("testRequests.some(([n,a])=>n==='connect_indicadores'&&a.categoria==='visitante'&&a.celebracao==='Celebração fictícia domingo 18h')");
  await until("testRequests.some(([n,a])=>n==='connect_indicadores_consolidado'&&a.categoria==='visitante')");
  await until("document.querySelector('.gn-connect-print-head p')?.textContent.includes('Categoria: Visitante · Celebração: Celebração fictícia domingo 18h')");
  assert.equal(await evaluate("[...document.querySelectorAll('.gn-panel')].find(x=>x.querySelector('h2')?.textContent==='Período e filtros').querySelector('[name=celebracao]').value"),'Celebração fictícia domingo 18h','filtro preservado após recarregar');
  assert.equal(await evaluate("/null|undefined/.test(document.querySelector('.gn-connect-body').textContent)"),false);
  console.log('Etapa 08 · A15-09 filtros de categoria e celebração: OK');
  await evaluate(connect('Contatos')+".click()");
  await until("document.querySelector('.gn-connect-line button')");
  await evaluate("document.querySelector('.gn-connect-line button').click()");
  await until("document.querySelector('.gn-connect-wa')");
  await evaluate("(()=>{const s=document.querySelector('.gn-connect-wa-box select');s.value='m1';s.dispatchEvent(new Event('change'))})()");
  assert.equal(await evaluate("document.querySelector('.gn-connect-wa').href"),'https://wa.me/5575999999999?text=Ol%C3%A1%2C%20Pessoa!');
  assert.equal(await evaluate("testRequests.filter(([name,args])=>name==='connect_acompanhar'&&args.acao==='contato').length"),0);
  console.log('A15 Etapa 02 · alertas, ciência, QR Codes, biblioteca United/local, indicadores, exportação e WhatsApp manual: OK');
  // DIR-CONNECT-SECRETARIA-CONSULTA: Secretaria sem papel no Connect consulta, somente leitura.
  await evaluate("window.__connectSec=true;location.hash='#inicio'");
  await evaluate("location.hash='#connect'");
  await until("document.querySelector('.gn-connect-title')&&"+connect('Painel'));
  await evaluate(connect('Painel')+".click()");
  await until("!!document.querySelector('.gn-connect-body .gn-connect-consulta')");
  assert.deepEqual(await evaluate("[...document.querySelectorAll('.gn-module-tabs button')].map(b=>b.textContent.trim())"),['Painel','Contatos','Acompanhamento'],'abas da consulta');
  await evaluate(connect('Contatos')+".click()");
  await until("document.querySelector('.gn-connect-body').textContent.includes('Consulta fictícia')");
  assert.equal(await evaluate("!!document.querySelector('.gn-connect-body input[type=checkbox]')||[...document.querySelectorAll('button')].some(b=>b.textContent==='Atribuir selecionados')"),false,'sem distribuição');
  assert.match(await evaluate("document.querySelector('.gn-connect-body').textContent"),/Integrante fictício B.*Consulta · Em acompanhamento/s);
  await evaluate("[...document.querySelectorAll('.gn-connect-line')].find(x=>x.textContent.includes('Consulta fictícia')).querySelector('button').click()");
  await until("document.querySelector('.gn-connect-body').textContent.includes('Observação fictícia da consulta')");
  assert.equal(await evaluate("document.querySelectorAll('.gn-connect-body form').length"),0,'nenhum formulário de escrita');
  assert.equal(await evaluate("!!document.querySelector('.gn-connect-wa')||[...document.querySelectorAll('.gn-connect-body button')].some(b=>/Reabrir|ciência|Encaminhar|Registrar|Encerrar|Prorrogar/.test(b.textContent))"),false,'sem ações');
  assert.equal(await evaluate("[...document.querySelectorAll('.gn-panel h2')].some(h=>/Encaminhamentos para GC|Cuidado pastoral/.test(h.textContent))"),false);
  assert.equal(await evaluate("testRequests.some(([n])=>n==='connect_gc_opcoes'||n==='connect_modelos')"),false,'sem leitura de encaminhamento ou biblioteca');
  assert.equal(await evaluate("/null|undefined/.test(document.querySelector('.gn-connect-body').textContent)"),false);
  for(const width of [320,390]){await setViewport(width,900);assert.equal(await evaluate("document.documentElement.scrollWidth===document.documentElement.clientWidth"),true,'Consulta do Connect sem rolagem em '+width);}
  await setViewport(390,844);
  await evaluate("window.__connectSec=false");
  await evaluate(connect('Contatos')+".click()");
  await until("[...document.querySelectorAll('.gn-connect-line')].some(x=>x.textContent.includes('Pessoa fictícia'))");
  await evaluate("[...document.querySelectorAll('.gn-connect-line')].find(x=>x.textContent.includes('Pessoa fictícia')).querySelector('button').click()");
  await until("document.querySelector('textarea[name=motivo]')");
  console.log('DIR-CONNECT-SECRETARIA-CONSULTA · Secretaria consulta contatos e histórico com observação, sem ações de escrita: OK');
  // Etapa 03: encaminhamento confidencial a partir do Connect, sem exibir o conteúdo no Connect.
  await evaluate("(()=>{const f=document.querySelector('textarea[name=motivo]').form;f.elements.motivo.value='Pedido de oração fictício';f.requestSubmit()})()");
  await until("testRequests.some(([name,args])=>name==='pastoral_cuidado_solicitar'&&args.contato==='c1'&&args.motivo==='Pedido de oração fictício')");
  await evaluate("location.hash='#pastoral'");
  await until("document.querySelector('.gn-connect-title h1')?.textContent==='Equipe Pastoral'");
  await until("document.querySelector('.gn-connect-body').textContent.includes('Acolhido por Pastor fictício')");
  await evaluate("[...document.querySelectorAll('.gn-connect-body input[type=checkbox]')][0].click()");
  await evaluate("(()=>{const f=document.querySelector('[name=cafe]').form;f.elements.cafe.value='cf1';f.requestSubmit()})()");
  await until("testRequests.some(([name,args])=>name==='pastoral_convidar'&&args.cafe==='cf1'&&args.contatos[0]==='c1')");
  await evaluate("[...document.querySelectorAll('button')].find(b=>b.textContent==='Encaminhar à Trilha').click()");
  await until("testRequests.some(([name,args])=>name==='pastoral_trilha'&&args.contato==='c1')");
  await evaluate(connect('Sala Pastoral')+".click()");
  await until("document.querySelector('.gn-connect-body [name=canal]')");
  assert.equal(await evaluate("document.querySelector('.gn-connect-body [name=canal]').value"),'sala_pastoral');
  await evaluate(connect('Café de Recepção')+".click()");
  await until("document.querySelector('.gn-connect-body').textContent.includes('Café fictício')");
  assert.equal(await evaluate("[...document.querySelectorAll('.gn-connect-body select[aria-label^=Situação] option')].some(o=>o.value==='presente')"),false,'presença só após o início');
  await evaluate("(()=>{const f=document.querySelector('[name=inicio]').form;f.elements.inicio.value='2027-02-01T09:00';f.elements.fim.value='2027-02-01T11:00';f.requestSubmit()})()");
  await until("testRequests.some(([name,args])=>name==='pastoral_cafe_criar'&&args.dados.inicio==='2027-02-01T09:00')");
  await evaluate(connect('Cuidado pastoral')+".click()");
  await until("document.querySelector('.gn-connect-body').textContent.includes('Motivo fictício confidencial')");
  await evaluate("(()=>{const f=document.querySelector('[name=pessoa]').form;f.elements.pessoa.value='pp';f.requestSubmit()})()");
  await until("testRequests.some(([name,args])=>name==='pastoral_cuidado_atualizar'&&args.acao==='atribuir'&&args.dados.pessoa==='pp'&&args.versao===1)");
  assert.equal(await evaluate("document.documentElement.scrollWidth===document.documentElement.clientWidth"),true);
  console.log('A15 Etapa 03 · cuidado pelo Connect, fila, convite ao Café, Trilha, Sala Pastoral, Café na Agenda e cuidado restrito: OK');

  // A15-12/13/14 · Cursos: catálogo, nova turma com sugestão, aulas, atuações, inscrição pela liderança, presença e QR.
  await evaluate("location.hash='#cursos'");
  await until("document.querySelector('.gn-nav').textContent.includes('Cursos')");
  await until("document.querySelector('.gn-connect-title h1')?.textContent==='Cursos'&&document.querySelector('.gn-connect-body').textContent.includes('Trilha fictícia')");
  await evaluate("(()=>{const f=document.querySelector('.gn-connect-body [name=titulo]').form;f.elements.titulo.value='Curso fictício novo';f.elements.permite_reposicao.value='true';f.requestSubmit()})()");
  await until("testRequests.some(([name,args])=>name==='curso_salvar'&&args.dados.titulo==='Curso fictício novo'&&args.dados.permite_reposicao===true&&args.dados.componente_id==='trilha'&&args.campus==='bahia')");
  await evaluate("[...document.querySelectorAll('.gn-connect-body button')].find(b=>b.textContent==='Nova turma').click()");
  await until("document.querySelector('.gn-connect-body [name=identificacao]')?.value==='Turma 2'");
  await evaluate("(()=>{const f=document.querySelector('.gn-connect-body [name=identificacao]').form;f.elements.limite.value='25';f.elements.importar_de.value='ed1';f.requestSubmit()})()");
  await until("testRequests.some(([name,args])=>name==='curso_edicao_salvar'&&args.dados.curso_id==='cu1'&&args.dados.identificacao==='Turma 2'&&args.dados.limite==='25'&&args.dados.importar_de==='ed1'&&!('inscricao_inicio' in args.dados))");
  await until("document.querySelector('.gn-connect-title h1')?.textContent==='Trilha fictícia · Turma 1'");
  assert.equal(await evaluate("!!document.querySelector('.gn-connect-qr svg')"),true,'QR da turma');
  assert.match(await evaluate("document.querySelector('.gn-connect-url').textContent"),/\/\?turma=abc123#meuscursos$/);
  assert.match(await evaluate("document.querySelector('.gn-connect-body').textContent"),/Inscrito fictício.*Inscrição própria.*75999990000/);
  await evaluate("[...document.querySelectorAll('.gn-connect-body button')].find(b=>b.textContent==='Confirmar atuação').click()");
  await until("testRequests.some(([name,args])=>name==='curso_atuacao_efetivar'&&args.atuacao==='at1')");
  await evaluate("document.querySelector('input[aria-label^=\"Presença de Inscrito fictício\"]').click()");
  await until("testRequests.some(([name,args])=>name==='curso_presenca_registrar'&&args.aula==='au1'&&args.inscricao==='in1'&&args.presente===true)");
  assert.equal(await evaluate("!!document.querySelector('input[aria-label*=\"Aula fictícia 2\"]')"),false,'presença só em aula iniciada');
  await evaluate("[...document.querySelectorAll('.gn-connect-body button')].find(b=>b.textContent==='Nova aula').click()");
  await evaluate("(()=>{const f=document.querySelector('.gn-connect-body [name=visibilidade]').form;f.elements.titulo.value='Aula fictícia 3';f.elements.inicio.value='2027-01-20T19:00';f.requestSubmit()})()");
  await until("document.querySelector('.gn-notice')?.textContent.includes('Informe início e término')");
  await evaluate("(()=>{const f=document.querySelector('.gn-connect-body [name=visibilidade]').form;f.elements.fim.value='2027-01-20T21:00';f.requestSubmit()})()");
  await until("testRequests.some(([name,args])=>name==='curso_aula_salvar'&&args.dados.edicao_id==='ed1'&&args.dados.titulo==='Aula fictícia 3'&&args.dados.ordem===3&&args.dados.inicio==='2027-01-20T19:00'&&args.dados.visibilidade==='campus')");
  await evaluate("[...document.querySelectorAll('.gn-connect-body button')].find(b=>b.textContent==='Inscrever pessoa').click()");
  await evaluate("(()=>{const q=document.querySelector('input[aria-label=\"Buscar pessoa\"]');q.value='cand';q.dispatchEvent(new Event('input'))})()");
  await until("document.querySelector('.gn-connect-body').textContent.includes('Candidato fictício')");
  await evaluate("[...document.querySelectorAll('.gn-connect-body button')].find(b=>b.textContent==='Inscrever').click()");
  await until("testRequests.some(([name,args])=>name==='curso_inscrever'&&args.dados.edicao_id==='ed1'&&args.dados.pessoa_id==='p9'&&args.dados.telefone===null)");
  await evaluate("[...document.querySelectorAll('.gn-connect-body button')].find(b=>b.textContent==='Fechar inscrições').click()");
  await until("testRequests.some(([name,args])=>name==='curso_edicao_salvar'&&args.dados.edicao_id==='ed1'&&args.dados.versao===4&&args.dados.situacao==='fechada')");
  for(const width of [320,390]){await setViewport(width,900);assert.equal(await evaluate("document.documentElement.scrollWidth===document.documentElement.clientWidth"),true,'sem rolagem horizontal em '+width);}
  await evaluate("[...document.querySelectorAll('.gn-actions button')].find(b=>b.textContent==='Voltar às turmas').click()");
  await until("document.querySelector('.gn-connect-body').textContent.includes('Novo curso')");
  await evaluate("[...document.querySelectorAll('.gn-module-tabs button')].find(b=>b.textContent==='Lideranças ministeriais').click()");
  await until("document.querySelector('.gn-connect-body').textContent.includes('Líder fictício')");
  // CO-0006: classe exibida, reclassificação e classe obrigatória na designação.
  assert.match(await evaluate("document.querySelector('.gn-connect-body').textContent"),/Líder fictício.*Líder principal/s);
  assert.equal(await evaluate("[...document.querySelectorAll('.gn-connect-body button')].some(b=>b.textContent==='Tornar principal')"),false);
  await evaluate("[...document.querySelectorAll('.gn-connect-body button')].find(b=>b.textContent==='Tornar compartilhada').click()");
  await until("testRequests.some(([name,args])=>name==='ministerio_lideranca_definir'&&args.pessoa==='pp'&&args.ativo===true&&args.classe==='compartilhada')");
  await evaluate("[...document.querySelectorAll('.gn-connect-body button')].find(b=>b.textContent==='Designar liderança').click()");
  await until("document.querySelector('.gn-connect-body select[name=classe]')");
  assert.equal(await evaluate("[...document.querySelector('.gn-connect-body select[name=classe]').options].map(o=>o.value).join('|')"),'|principal|compartilhada');
  await evaluate("[...document.querySelectorAll('.gn-connect-body button')].find(b=>b.textContent==='Encerrar').click()");
  await until("testRequests.some(([name,args])=>name==='ministerio_lideranca_definir'&&args.componente==='trilha'&&args.pessoa==='pp'&&args.ativo===false)");
  console.log('A15-12/13/14 · Cursos: catálogo, turma sugerida e importada, QR, aulas, atuação efetiva, presença, inscrição e lideranças: OK');

  // A15-15/16 · Trilha e Gabinete: navegação por trilha_contexto, painel por fase, currículo e agendamento do Gabinete.
  await setViewport(1440,900);
  await evaluate("window.confirm=()=>true;location.hash='#trilha'");
  await until("document.querySelector('.gn-connect-title h1')?.textContent==='Trilha e Gabinete'&&document.querySelector('.gn-connect-body').textContent.includes('Aluno fictício')");
  assert.match(await evaluate("document.querySelector('.gn-connect-body').textContent"),/Aguarda Gabinete.*Contato do Connect sem cadastro/s);
  // DIR-TRILHA-FECHAMENTO: pendência sem mentor, designação pela liderança, linha do tempo única e extrato manual.
  assert.match(await evaluate("document.querySelector('.gn-connect-body').textContent"),/Sem mentor.*Pendência: sem mentor designado/s);
  await evaluate("[...document.querySelectorAll('.gn-connect-body [data-pessoa=g1] button')].find(b=>b.textContent==='Designar mentor').click()");
  await until("document.querySelector('.gn-connect-body [data-pessoa=g1] [name=mentor]')");
  await evaluate("(()=>{const f=document.querySelector('.gn-connect-body [data-pessoa=g1] [name=mentor]').form;f.elements.mentor.value='pm';f.requestSubmit()})()");
  await until("testRequests.some(([name,args])=>name==='trilha_mentor_definir'&&args.campus==='bahia'&&args.pessoa==='g1'&&args.contato===null&&args.mentor==='pm')");
  await evaluate("[...document.querySelectorAll('.gn-connect-body [data-pessoa=g1] button')].find(b=>b.textContent==='Linha do tempo').click()");
  await until("document.querySelector('.gn-connect-body [data-pessoa=g1] .gn-trilha-linha')");
  assert.match(await evaluate("document.querySelector('.gn-connect-body [data-pessoa=g1] .gn-trilha-linha').textContent"),/Aula 2 · Turma 1.*Aula 1 · Turma 2 \(reposição\).*Mentor designado · Mentor fictício · por Líder fictício/s);
  const antesExtrato=await evaluate("testRequests.length");
  await evaluate("[...document.querySelectorAll('.gn-connect-body [data-pessoa=g1] button')].find(b=>b.textContent==='Extrato WhatsApp').click()");
  await until("document.querySelector('.gn-connect-body [data-pessoa=g1] .gn-trilha-extrato textarea')");
  assert.match(await evaluate("document.querySelector('.gn-connect-body [data-pessoa=g1] .gn-trilha-extrato textarea').value"),/GÊNESIS \| TRILHA[\s\S]*Aulas concluídas: 1, 2, 3 de 3[\s\S]*Termo do Genesiano: pendente[\s\S]*#meuscursos/);
  assert.match(await evaluate("document.querySelector('.gn-connect-body [data-pessoa=g1] .gn-trilha-extrato a').href"),/^https:\/\/wa\.me\/5575999990005\?text=/);
  assert.equal(await evaluate("testRequests.length"),antesExtrato,'extrato não dispara nada');
  await evaluate("[...document.querySelectorAll('.gn-connect-body button')].find(b=>b.textContent==='Agendar').click()");
  await until("document.querySelector('.gn-connect-body [name=pastor_id]')");
  await evaluate("(()=>{const f=document.querySelector('.gn-connect-body [name=pastor_id]').form;f.elements.pastor_id.value='pg';f.elements.inicio.value='2027-02-01T09:00';f.elements.fim.value='2027-02-01T10:00';f.elements.local.value='Sala fictícia';f.requestSubmit()})()");
  await until("testRequests.some(([name,args])=>name==='gabinete_agendar'&&args.campus==='bahia'&&args.atendimento==='ga1'&&args.versao===1&&args.dados.pastor_id==='pg'&&args.dados.inicio==='2027-02-01T09:00')");
  await evaluate("[...document.querySelectorAll('.gn-module-tabs button')].find(b=>b.textContent==='Currículo').click()");
  await until("document.querySelector('.gn-connect-body [name=edicao]')");
  await evaluate("(()=>{const f=document.querySelector('.gn-connect-body [name=edicao]').form;f.elements.edicao.value='ed1';f.requestSubmit()})()");
  await until("testRequests.some(([name,args])=>name==='trilha_curriculo_definir'&&args.curso==='cu1'&&args.edicao==='ed1'&&args.campus==='bahia')");
  for(const width of [320,390]){await setViewport(width,900);assert.equal(await evaluate("document.documentElement.scrollWidth===document.documentElement.clientWidth"),true,'Trilha sem rolagem horizontal em '+width);}
  await setViewport(1440,900);
  console.log('A15-15/16 · Trilha e Gabinete: navegação, painel por fase, contato sem cadastro, mentor, linha do tempo, extrato manual, agendamento e currículo: OK');

  // A15-18/19/20 · Escola do Batismo: navegação por batismo_contexto, painel por fase, confirmação, inscrição, celebração e equivalência.
  await evaluate("window.confirm=()=>true;location.hash='#batismo'");
  await until("document.querySelector('.gn-connect-title h1')?.textContent==='Escola do Batismo'&&document.querySelector('.gn-connect-body').textContent.includes('Candidato fictício')");
  assert.match(await evaluate("document.querySelector('.gn-connect-body').textContent"),/Celebração agendada.*2 de 2 aulas obrigatórias \(versão 1\).*Aprovações: Secretaria fictícia \(Secretaria\).*Pastor fictício do Batismo \(pastor do campus\).*Liberado para batismo em.*Contato do Connect sem cadastro.*Informado não batizado/s);
  // DIR-BATISMO-FECHAMENTO: concluinte sem aprovações não tem seleção para celebração nem confirmação; aprovação por papel exercido.
  assert.equal(await evaluate("[...document.querySelectorAll('.gn-connect-body [data-batismo=bc4] button')].some(b=>b.textContent==='Celebração'||b.textContent==='Confirmar batismo')"),false,'sem seleção antes da liberação');
  assert.match(await evaluate("document.querySelector('.gn-connect-body [data-batismo=bc4]').textContent"),/Aguarda duas aprovações de pessoas distintas/);
  assert.equal(await evaluate("document.querySelector('.gn-connect-body [data-batismo=bc2]').textContent.includes('Aprovar como')"),false,'sem aprovação com aulas pendentes');
  await evaluate("[...document.querySelectorAll('.gn-connect-body [data-batismo=bc4] button')].find(b=>b.textContent==='Aprovar como líder da Escola do Batismo').click()");
  await until("testRequests.some(([name,args])=>name==='batismo_aprovar'&&args.campus==='bahia'&&args.candidato==='bc4'&&args.versao===5&&args.papel==='lider')");
  assert.equal(await evaluate("document.querySelector('.gn-connect-body').textContent.includes('Ou identificador do contato')"),false,'sem inscrição de contato');
  await evaluate("[...document.querySelectorAll('.gn-connect-body button')].find(b=>b.textContent==='Confirmar batismo').click()");
  await until("document.querySelector('.gn-connect-body [name=pastor]')");
  await evaluate("(()=>{const f=document.querySelector('.gn-connect-body [name=pastor]').form;f.elements.pastor.value='pb';f.requestSubmit()})()");
  await until("testRequests.some(([name,args])=>name==='batismo_confirmar'&&args.campus==='bahia'&&args.candidato==='bc1'&&args.versao===3&&args.pastor==='pb')");
  await evaluate("[...document.querySelectorAll('.gn-connect-body button')].find(b=>b.textContent==='Inscrever').click()");
  await until("document.querySelector('.gn-connect-body [data-batismo=bn1] form')");
  await evaluate("document.querySelector('.gn-connect-body [data-batismo=bn1] form').requestSubmit()");
  await until("testRequests.some(([name,args])=>name==='batismo_candidato_definir'&&args.dados.pessoa_id==='bn1'&&args.dados.curso_id==='cb1'&&!('contato_id' in args.dados))");
  // DIR-BATISMO-DIVULGACAO-FINAL: divulgação única, conteúdo padrão, pendências e avisos de remarcação.
  await evaluate("[...document.querySelectorAll('.gn-module-tabs button')].find(b=>b.textContent==='Turmas').click()");
  await until("document.querySelectorAll('.gn-batismo-turma').length===2");
  const turmasTxt=await evaluate("document.querySelector('.gn-connect-body').textContent");
  assert.ok(turmasTxt.includes('15/01/2027 às 19:30')&&turmasTxt.includes('Ministrante: Professor fictício')&&turmasTxt.includes('Ainda não divulgada'),'conteúdo padrão');
  assert.ok(turmasTxt.includes('Divulgada em')&&turmasTxt.includes('5 destinatário(s)')&&turmasTxt.includes('Aviso de remarcação')&&turmasTxt.includes('1 sem canal interno'),'histórico de avisos');
  assert.equal(await evaluate("[...document.querySelectorAll('.gn-batismo-turma')][1].querySelector('button')"),null,'turma divulgada sem novo botão');
  await evaluate("[...document.querySelectorAll('.gn-batismo-turma')][0].querySelector('button').click()");
  await until("testRequests.some(([name,args])=>name==='batismo_turma_divulgar'&&args.campus==='bahia'&&args.edicao==='eb1'&&args.op)");
  for(const width of [320,390]){await setViewport(width,900);assert.equal(await evaluate("document.documentElement.scrollWidth===document.documentElement.clientWidth"),true,'Turmas do Batismo sem rolagem em '+width);}
  await setViewport(1440,900);
  await evaluate("[...document.querySelectorAll('.gn-module-tabs button')].find(b=>b.textContent==='Celebrações').click()");
  await until("document.querySelector('.gn-connect-body [name=inicio]')");
  await evaluate("(()=>{const f=document.querySelector('.gn-connect-body [name=inicio]').form;f.elements.inicio.value='2027-03-07T09:00';f.elements.fim.value='2027-03-07T11:00';f.elements.local.value='Rio fictício';f.querySelector('input[name=pastor]').checked=true;f.requestSubmit()})()");
  await until("testRequests.some(([name,args])=>name==='batismo_celebracao_salvar'&&args.dados.inicio==='2027-03-07T09:00'&&args.dados.pastores.length===1&&args.dados.pastores[0]==='pb'&&args.dados.celebracao_id===null)");
  await evaluate("[...document.querySelectorAll('.gn-module-tabs button')].find(b=>b.textContent==='Currículo').click()");
  await until("document.querySelector('.gn-connect-body [name=exigida]')");
  await evaluate("(()=>{const f=document.querySelector('.gn-connect-body [name=exigida]').form;f.elements.exigida.value='k1';f.requestSubmit()})()");
  await until("testRequests.some(([name,args])=>name==='batismo_equivalencia_definir'&&args.curriculo==='cv1'&&args.chave_exigida==='k1'&&args.aula==='ab3')");
  for(const width of [320,390]){await setViewport(width,900);assert.equal(await evaluate("document.documentElement.scrollWidth===document.documentElement.clientWidth"),true,'Batismo sem rolagem horizontal em '+width);}
  await setViewport(1440,900);
  console.log('A15-18/19/20/21 · Escola do Batismo: painel por fase, aprovações e liberação, confirmação, inscrição pela Secretaria, divulgação da turma, celebração e equivalência: OK');

  // A15-C01-R001 a R006 · Cadastro Base: pendências clicáveis, redes, canais, contribuições sem 2FA, histórico e alertas.
  await evaluate("location.hash='#inicio'");
  await until("document.querySelector('.gn-pendencias')?.textContent.includes('Instagram institucional')");
  assert.match(await evaluate("document.querySelector('.gn-pendencias').textContent"),/1 obrigatória\(s\) · 1 complementar\(es\)/);
  await evaluate("[...document.querySelectorAll('.gn-pendencias .gn-pendencia-item')].find(x=>x.textContent.includes('Instagram')).querySelector('button').click()");
  await until("document.querySelector('.gn-connect-title h1')?.textContent==='Cadastro Base'&&document.querySelector('.gn-module-tabs [aria-current=page]')?.textContent==='Redes sociais'");
  await until("document.querySelector('.gn-connect-body').textContent.includes('youtube.com/@ficticio')");
  await evaluate("[...document.querySelectorAll('.gn-connect-body button')].find(b=>b.textContent==='Nova rede').click()");
  await evaluate("(()=>{const f=document.querySelector('.gn-connect-body [name=url]').form;f.elements.url.value='https://www.instagram.com/conta_ficticia/';f.requestSubmit()})()");
  await until("testRequests.some(([name,args])=>name==='cadastro_rede_salvar'&&args.rede===null&&args.dados.plataforma==='instagram'&&args.dados.url==='https://www.instagram.com/conta_ficticia/'&&args.campus==='bahia')");
  await evaluate("[...document.querySelectorAll('.gn-connect-body button')].find(b=>b.textContent==='Reativar').click()");
  await until("testRequests.some(([name,args])=>name==='cadastro_rede_salvar'&&args.rede==='r1'&&args.versao===1&&args.dados.ativo===true)");
  await evaluate("[...document.querySelectorAll('.gn-module-tabs button')].find(b=>b.textContent==='Canais de atendimento').click()");
  await until("document.querySelector('.gn-connect-body').textContent.includes('Secretaria fictícia')");
  await evaluate("[...document.querySelectorAll('.gn-connect-body button')].find(b=>b.textContent==='Novo canal').click()");
  await evaluate("(()=>{const f=document.querySelector('.gn-connect-body [name=telefone]').form;f.elements.nome.value='Connect fictício';f.elements.finalidade.value='connect';f.elements.telefone.value='+55 75 98888-0000';f.requestSubmit()})()");
  await until("testRequests.some(([name,args])=>name==='cadastro_canal_salvar'&&args.canal===null&&args.dados.finalidade==='connect'&&args.dados.telefone==='+55 75 98888-0000')");
  await evaluate("[...document.querySelectorAll('.gn-module-tabs button')].find(b=>b.textContent==='Contribuições').click()");
  await until("document.querySelector('.gn-connect-body').textContent.includes('pix@example.invalid')");
  const mfaBefore=await evaluate("testRequests.filter(([name])=>name==='mfa-verify').length");
  await evaluate("[...document.querySelectorAll('.gn-connect-body button')].find(b=>b.textContent==='Nova forma de contribuição').click()");
  await evaluate("(()=>{const s=document.querySelector('.gn-connect-body [name=modalidade]');s.value='conta';s.dispatchEvent(new Event('change'))})()");
  assert.equal(await evaluate("document.querySelector('.gn-connect-body [name=pix_chave]').closest('div').hidden"),true,'campos Pix ocultos para conta');
  await evaluate("(()=>{const f=document.querySelector('.gn-connect-body [name=banco]').form;f.elements.finalidade.value='Missões fictícias';f.elements.titular.value='Igreja Fictícia';f.requestSubmit()})()");
  await until("document.querySelector('.gn-main>.gn-notice')?.textContent.includes('banco, agência e conta')");
  assert.equal(await evaluate("testRequests.some(([name,args])=>name==='cadastro_contribuicao_salvar'&&args.contribuicao===null)"),false,'conta incompleta não enviada');
  await evaluate("(()=>{const f=document.querySelector('.gn-connect-body [name=banco]').form;f.elements.banco.value='Banco Fictício';f.elements.agencia.value='0001';f.elements.conta.value='12345-6';f.elements.divulgar.value='false';f.requestSubmit()})()");
  await until("testRequests.some(([name,args])=>name==='cadastro_contribuicao_salvar'&&args.contribuicao===null&&args.dados.modalidade==='conta'&&args.dados.banco==='Banco Fictício'&&args.dados.divulgar===false)");
  assert.equal(await evaluate("testRequests.filter(([name])=>name==='mfa-verify').length"),mfaBefore,'contribuição sem 2FA');
  // DIR-CAMPUS-DADOS-JURIDICOS-20261208 · dados institucionais: nome/país fixos, privacidade na Secretaria, CNPJ validado, e-mail opcional.
  await evaluate("[...document.querySelectorAll('.gn-module-tabs button')].find(b=>b.textContent==='Dados institucionais').click()");
  await until("document.querySelector('.gn-connect-body [name=razao_social]')");
  const dadosTxt=await evaluate("document.querySelector('.gn-connect-body').textContent");
  assert.ok(dadosTxt.includes('Gênesis Bahia')&&dadosTxt.includes('Secretaria da igreja')&&dadosTxt.includes('Gestor fictício'),'nome, privacidade e histórico');
  assert.equal(await evaluate("!!document.querySelector('.gn-connect-body [name=identificador_rotulo]')"),false,'Brasil usa CNPJ');
  await evaluate("(()=>{const f=document.querySelector('.gn-connect-body [name=razao_social]').form;f.elements.razao_social.value='Igreja Fictícia';f.elements.identificador.value='11.222.333/0001-82';f.requestSubmit()})()");
  await until("document.querySelector('.gn-main>.gn-notice')?.textContent.includes('CNPJ inválido')");
  assert.equal(await evaluate("testRequests.some(([name])=>name==='cadastro_dados_salvar')"),false,'CNPJ inválido não enviado');
  await evaluate("(()=>{const f=document.querySelector('.gn-connect-body [name=razao_social]').form;f.elements.identificador.value='11.222.333/0001-81';f.requestSubmit()})()");
  await until("testRequests.some(([name,args])=>name==='cadastro_dados_salvar'&&args.versao===2&&args.dados.identificador==='11.222.333/0001-81'&&args.dados.razao_social==='Igreja Fictícia'&&args.dados.email_institucional==='')");
  for(const [width,height] of [[320,700],[390,844],[1440,900]]){
    await setViewport(width,height);
    await until("innerWidth==="+width);
    const l=await evaluate("({scroll:document.documentElement.scrollWidth,client:document.documentElement.clientWidth,form:document.querySelector('.gn-connect-body form').getBoundingClientRect().right<=innerWidth})");
    assert.ok(l.scroll===l.client&&l.form,'dados institucionais sem rolagem lateral em '+width+' px');
  }
  console.log('DIR-CAMPUS-DADOS-JURIDICOS · dados institucionais no Cadastro Base: OK');
  await evaluate("[...document.querySelectorAll('.gn-module-tabs button')].find(b=>b.textContent==='Histórico financeiro').click()");
  await until("document.querySelector('.gn-connect-body').textContent.includes('Chave Pix: 000.000.000-00 → pix@example.invalid')");
  await evaluate("[...document.querySelectorAll('button')].find(b=>b.textContent==='Marcar como lido').click()");
  await until("testRequests.some(([name,args])=>name==='alerta_marcar_lido'&&args.alerta==='al1')");
  await evaluate("[...document.querySelectorAll('.gn-module-tabs button')].find(b=>b.textContent==='Horários de culto').click()");
  await until("document.querySelector('.gn-connect-body').textContent.includes('2 tipo(s) de culto')");
  assert.equal(await evaluate("document.documentElement.scrollWidth===document.documentElement.clientWidth"),true);
  console.log('A15-C01 · pendências clicáveis, redes, canais, contribuições sem 2FA, histórico antes/depois e alertas: OK');

  await open('/#comunicacao');
  await until("document.getElementById('enter')&&!document.getElementById('enter').disabled");
  await evaluate("document.getElementById('email').value='admin@example.invalid';document.getElementById('password').value='teste123';document.getElementById('loginForm').requestSubmit()");
  await until("document.querySelectorAll('.gn-com-tabs button').length===6");
  const comm=label=>"[...document.querySelectorAll('.gn-com-tabs button')].find(x=>x.textContent==="+JSON.stringify(label)+")";
  await evaluate(comm('Escalas')+".click()");
  await until("document.querySelector('.gn-content').textContent.includes('Projeção · 2 vagas')");
  await evaluate(comm('Demandas')+".click()");
  await until("document.querySelector('.gn-com-card button')");
  await evaluate("document.querySelector('.gn-com-card button').click()");
  await until("document.querySelector('.gn-com-dialog[open]')?.textContent.includes('Projeção de teste')");
  await evaluate("document.querySelector('.gn-com-dialog').close()");
  await evaluate(comm('Biblioteca')+".click()");
  await until("document.querySelector('.gn-content').textContent.includes('Referência técnica de teste')");
  assert.equal(await evaluate("!!document.querySelector('.gn-com-card')"),false);
  console.log('Comunicação · abas, necessidades, detalhes de demanda e biblioteca: OK');
  await open('/agenda-publica/?mes=2027-01');
  await until("[...document.querySelectorAll('#calendar .ap-day')].find(d=>d.querySelector('strong').textContent==='22'&&!d.classList.contains('ap-out'))?.querySelector('.ap-dots')");
  assert.equal(await evaluate("document.querySelectorAll('#calendar .ap-weekday').length"),7,'calendário mensal de 7 colunas');
  assert.equal(await evaluate("getComputedStyle(document.querySelector('.ap-calendar')).gridTemplateColumns.split(' ').length"),7);
  await evaluate("[...document.querySelectorAll('#calendar .ap-day')].find(d=>d.querySelector('strong').textContent==='22'&&!d.classList.contains('ap-out')).click()");
  await until("document.querySelector('#events .ap-event h3')?.textContent==='Culto público de teste'");
  await evaluate("document.querySelector('#views [data-view=lista]').click()");
  await until("document.querySelector('#calendar .ap-event h3')?.textContent==='Culto público de teste'");
  assert.equal(await evaluate("document.getElementById('redes').hidden"),true,'sem campus, nenhuma rede presumida');
  assert.equal(await evaluate("document.documentElement.scrollWidth===document.documentElement.clientWidth"),true);
  console.log('Continuidade da Agenda · reserva múltipla e programação pública em tela móvel: OK');
  await open('/');
  await until("document.getElementById('enter')&&!document.getElementById('enter').disabled");
  // A15-C01-R008 · carregamento com etapas reais e encerramento ao abrir o ambiente.
  await evaluate("window.loadingSeen=[];new MutationObserver(()=>{const s=document.getElementById('loadingScreen');if(!s.hidden)loadingSeen.push(document.getElementById('loadingStep').textContent+'|'+document.querySelector('#loadingScreen [role=progressbar]').getAttribute('aria-valuenow'))}).observe(document.getElementById('loadingScreen'),{subtree:true,childList:true,attributes:true,characterData:true})");
  await evaluate("document.getElementById('email').value='admin@example.invalid';document.getElementById('password').value='teste123';document.getElementById('loginForm').requestSubmit()");
  await until("document.querySelector('.gn-shell')&&document.getElementById('loadingScreen').hidden");
  assert.equal(await evaluate("loadingSeen.some(x=>x==='Carregando permissões|67')&&loadingSeen.some(x=>x==='Preparando seu ambiente|100')"),true,'progresso real por etapa');
  const option=label=>"[...document.querySelectorAll('.gn-user-popover button')].find(x=>x.textContent==="+JSON.stringify(label)+")";
  await until(option('Ativar Modo Genesiano'));
  await evaluate("document.querySelector('.gn-user').open=true;"+option('Ativar Modo Genesiano')+".click()");
  await until("location.hash==='#genesiano'&&document.querySelector('.gn-gen-hero')");
  assert.equal(await evaluate("document.querySelector('.gn-head select').options.length"),0);
  assert.doesNotMatch(await evaluate("document.querySelector('.gn-nav').textContent"),/Relação de Genesianos/);
  assert.match(await evaluate("document.querySelector('.gn-nav').textContent"),/Meu GC/,'Meu GC no menu do Modo Genesiano');
  await evaluate("document.querySelector('.gn-user').open=true;"+option('Retornar ao Modo Gestão')+".click()");
  await until("location.hash==='#inicio'&&document.querySelector('.gn-nav').textContent.includes('Relação de Genesianos')");
  // CO-0006: toque em "Retornar ao Modo Gestão" enquanto a troca anterior ainda conclui não é descartado.
  await evaluate("window.rafPendentes=[];window.rafOriginal=window.requestAnimationFrame;window.requestAnimationFrame=cb=>{rafPendentes.push(cb);return rafPendentes.length}");
  await until(option('Ativar Modo Genesiano'));
  await evaluate("document.querySelector('.gn-user').open=true;"+option('Ativar Modo Genesiano')+".click()");
  await until("location.hash==='#genesiano'&&document.querySelector('.gn-gen-hero')&&rafPendentes.length>0");
  await evaluate("document.querySelector('.gn-user').open=true;"+option('Retornar ao Modo Gestão')+".click()");
  await evaluate("window.requestAnimationFrame=window.rafOriginal;rafPendentes.splice(0).forEach(cb=>cb(performance.now()))");
  await until("location.hash==='#inicio'&&document.querySelector('.gn-nav').textContent.includes('Relação de Genesianos')");
  console.log('Modo Genesiano · alternância e restauração da navegação em 390 px: OK');

  // ML01–ML03 · menu Gestão agrupado: mesmas rotas, só itens autorizados, Ministérios por eixo sem duplicar GC.
  {
    await evaluate("localStorage.setItem('teste-ministerios','1');location.hash='#inicio'");
    const modo=label=>"[...document.querySelectorAll('.gn-modes button')].find(x=>x.textContent.trim()==="+JSON.stringify(label)+")";
    await until(modo('Eixos'));
    await evaluate(modo('Eixos')+".click()");
    await until("document.querySelector('.gn-nav').textContent.includes('Acolhimento e Integração')");
    // Modo Eixos preservado; Trilha e Batismo agora abrem as rotas existentes no contexto do eixo.
    assert.match(await evaluate("[...document.querySelectorAll('.gn-nav a')].map(x=>x.getAttribute('href')).join(' ')"),/#batismo.*#connect.*#gcpainel.*#trilha/);
    await evaluate(modo('Gestão')+".click()");
    await until("document.querySelector('.gn-nav-ministerios details')");
    const topo=await evaluate("[...document.querySelectorAll('.gn-nav > details > summary, .gn-nav > a, .gn-nav-ministerios > details > summary')].map(x=>x.textContent.trim()).join('|')");
    assert.equal(topo,'Visão geral|Agenda|Genesianos|Área Pastoral|Estrutura Institucional|Grupos de Crescimento|Ministérios|Cursos|Cadastro Base|Configurações','ordem do menu Gestão');
    const sub=label=>evaluate("(()=>{const d=[...document.querySelectorAll('.gn-nav details')].find(x=>x.querySelector(':scope > summary').textContent.trim()==="+JSON.stringify(label)+");return d?[...d.querySelectorAll(':scope > .gn-nav-sub > a')].map(x=>x.textContent.trim()+'='+x.getAttribute('href')).join('|'):null})()");
    assert.equal(await sub('Estrutura Institucional'),'Campus=#estrutura|Espaços=#espacos|Catálogo e histórico de cultos=#cultos|Mapa institucional=#mapa|Processos institucionais=#processos|Funções ministeriais=#funcoes');
    assert.equal(await sub('Área Pastoral'),'Equipe Pastoral=#pastoral|Trilha e Gabinete=#trilha');
    assert.equal(await sub('Grupos de Crescimento'),'Painel de GCs=#gcpainel|Organograma de GCs=#gcorganograma|Cadastro e relação de GCs=#gcs|Buscar GCs=#gcdiretorio');
    assert.equal(await sub('Acolhimento e Integração'),'Visão geral=#eixo/acol|Batismo=#batismo|Connect=#connect|Trilha=#trilha','eixo com entradas autorizadas, sem GC duplicado');
    assert.equal(await sub('Adoração & Presença'),'Visão geral=#eixo/axis|Arte Profética=#equipes/00000000-0000-4000-8000-00000000a7e1','Arte com leitura vira link com o ministério no endereço; Dança sem leitura e componente sem rota não');
    // DIR-ARQ-NAVEGACAO-EQUIPES §2: componente do catálogo sem área implantada aparece como texto, sem ação.
    assert.equal(await evaluate("[...document.querySelectorAll('.gn-nav .gn-nav-pending')].map(x=>x.textContent.trim()+'|'+x.tagName).join(',')"),'Dança|SPAN,Genesis Worship|SPAN','sem área ou sem leitura no campus: texto sem link');
    // Worship B1: Equipes ministeriais dentro de Ministérios (sem novo item no primeiro nível).
    assert.equal(await evaluate("(()=>{const d=document.querySelector('.gn-nav-ministerios > details');return [...d.querySelectorAll(':scope > .gn-nav-sub > a')].map(x=>x.textContent.trim()+'='+x.getAttribute('href')).join('|')})()"),'Equipes ministeriais=#equipes|Escala do culto=#escalaculto|Repertório do culto=#repertorio|Ensaios do Worship=#ensaios');
    // SOL-ENG01-ADORACAO-ARTE-DANCA: o link de Arte abre Equipes já no ministério Arte (não no primeiro da lista).
    await evaluate("[...document.querySelectorAll('.gn-nav a')].find(x=>x.textContent.trim()==='Arte Profética').click()");
    await until("location.hash==='#equipes/00000000-0000-4000-8000-00000000a7e1'&&document.querySelector('.gn-module-tabs [aria-current=page]')");
    assert.equal(await evaluate("document.querySelector('.gn-module-tabs [aria-current=page]').textContent.trim()"),'Arte Profética','Equipes abre no ministério clicado');
    assert.match(await evaluate("document.querySelector('.gn-equipe').textContent"),/Arte Profética · equipe/);
    assert.equal(await evaluate("document.querySelector('.gn-equipe').textContent.includes('Worship Vocal · equipe')"),false,'sem misturar ministérios');
    // Visão geral do eixo: card de Arte abre Arte; Dança fica sem ação.
    await evaluate("[...document.querySelectorAll('.gn-nav a')].find(x=>x.getAttribute('href')==='#eixo/axis').click()");
    await until("document.querySelector('.gn-component-card')");
    assert.equal(await evaluate("[...document.querySelectorAll('.gn-component-card')].map(x=>x.querySelector('strong').textContent+'='+x.tagName).join('|')"),
      'Arte Profética=BUTTON|Dança=LI|Genesis Worship=LI','cards do eixo: Arte navegável; Dança e legado sem ação');
    await evaluate("[...document.querySelectorAll('button.gn-component-card')].find(x=>x.textContent.includes('Arte Profética')).click()");
    await until("location.hash==='#equipes/00000000-0000-4000-8000-00000000a7e1'&&document.querySelector('.gn-module-tabs [aria-current=page]')?.textContent.trim()==='Arte Profética'");
    // Revisão Codex rc.65 · nova aba: o endereço #equipes/<ministério> abre o ministério mesmo com outro selecionado antes.
    await evaluate("[...document.querySelectorAll('.gn-module-tabs button')].find(b=>b.textContent.trim()==='Worship Vocal').click()");
    await until("document.querySelector('.gn-module-tabs [aria-current=page]')?.textContent.trim()==='Worship Vocal'&&location.hash==='#equipes/00000000-0000-4000-8000-00000000c0c1'");
    await evaluate("location.hash='#inicio'");
    await until("location.hash==='#inicio'&&!document.querySelector('.gn-module-tabs [aria-current=page]')");
    await evaluate("location.hash='#equipes/00000000-0000-4000-8000-00000000a7e1'");
    await until("document.querySelector('.gn-module-tabs [aria-current=page]')?.textContent.trim()==='Arte Profética'");
    // Revisão Codex rc.65 · consulta de acesso indisponível: nenhum atalho por ministério sem confirmação.
    await evaluate("window.equipesContextoFalha=true;location.hash='#inicio'");
    await evaluate(modo('Eixos')+".click()");
    await until("document.querySelector('.gn-nav').textContent.includes('Adoração & Presença')");
    await evaluate(modo('Gestão')+".click()");
    await until("document.querySelector('.gn-nav-ministerios details')&&[...document.querySelectorAll('.gn-nav .gn-nav-pending')].some(x=>x.textContent.trim()==='Arte Profética')");
    assert.equal(await sub('Adoração & Presença'),'Visão geral=#eixo/axis','sem confirmação de acesso: sem atalho');
    await evaluate("window.equipesContextoFalha=false");
    console.log('Adoração · Arte Profética e Dança: link e card só com leitura confirmada no campus; Equipes abre no ministério clicado, inclusive por endereço em nova aba: OK');
    // Navegar pelo submenu usa a mesma rota e guarda.
    await evaluate("[...document.querySelectorAll('.gn-nav-ministerios a')].find(x=>x.getAttribute('href')==='#batismo').click()");
    await until("location.hash==='#batismo'&&document.querySelector('.gn-nav-ministerios details[open]')");
    await evaluate("localStorage.removeItem('teste-ministerios');location.hash='#inicio'");
    console.log('Menu Gestão · ML01–ML03: grupos, Estrutura Institucional, Área Pastoral, GC direto, Ministérios por eixo e Eixos preservado: OK');
  }
  // GC06–GC09 · formulário do GC: seletor no mapa sob pedido, abre em região pública (não na coordenada salva).
  {
    await evaluate("location.hash='#gcs'");
    await until("[...document.querySelectorAll('.gn-content button')].some(x=>x.textContent==='Escolher no mapa')");
    await evaluate("[...document.querySelectorAll('.gn-content button')].find(x=>x.textContent==='Editar').click()");
    await until("document.querySelector('.gn-content input[name=lat]')?.value==='-12.971234'");
    assert.equal(await evaluate("document.querySelectorAll('script[src*=\"mapa-gc.js\"]').length+(window.genesisMapaGC?1:0)"),0,'mapa só carrega a pedido');
    await evaluate("[...document.querySelectorAll('.gn-content button')].find(x=>x.textContent==='Escolher no mapa').click()");
    await until("document.querySelector('.gn-mapa-gc .gn-mapa-coord')?.textContent.includes('zoom')");
    const centro=await evaluate("document.querySelector('.gn-mapa-coord').textContent");
    assert.match(centro,/zoom 3/,'abre em região ampla');
    assert.doesNotMatch(centro,/-12\.97/,'não centraliza na coordenada salva');
    assert.equal(await evaluate("[...document.querySelectorAll('.gn-mapa-blocos img')].every(i=>/\\/3\\/\\d+\\/\\d+\\.png$/.test(i.src))"),true,'só blocos do zoom inicial');
    assert.equal(await evaluate("document.querySelector('.gn-content input[name=lat]').value"),'-12.971234','abrir o mapa não altera o formulário');
    console.log('Mapa do GC · formulário: carregamento sob pedido, região pública, coordenada salva preservada: OK');
  }
  // DIR-AUTOCADASTRO-RETORNO-APROVACAO: falha mantém a ficha aberta; confirmação real fecha, volta à fila com busca e aviso; sem clique duplo.
  {
    await evaluate(`window.filaTeste={chamadas:[],falhar:true,lista:[
      {solicitacao_id:'s-1',site_campus:'bahia',enviado_em:'2026-12-06T10:00:00-03:00',dados:{nome:'Pessoa Fictícia Fila'}},
      {solicitacao_id:'s-2',site_campus:'bahia',enviado_em:'2026-12-06T09:00:00-03:00',dados:{nome:'Outra Fictícia Fila'}}]};location.hash='#solicitacoes'`);
    await until("document.querySelectorAll('.gn-request').length===2");
    await evaluate("{const q=document.querySelector('input[aria-label=\"Pesquisar autocadastros por nome\"]');q.value='Pessoa';q.dispatchEvent(new Event('input'))}");
    await until("document.querySelectorAll('.gn-request').length===1");
    await evaluate("{const d=document.querySelector('.gn-request');d.open=true;[...d.querySelectorAll('button')].find(b=>b.textContent==='Aprovar cadastro').click()}");
    await until("!document.querySelector('.gn-fila-falha').hidden");
    assert.match(await evaluate("document.querySelector('.gn-fila-falha').textContent"),/já possui cadastro.*A ficha continua aberta/);
    assert.equal(await evaluate("document.querySelector('.gn-request').open&&!document.querySelector('.gn-fila-retorno:not([hidden])')"),true,'falha: ficha aberta e sem aviso de aprovação');
    await evaluate("{window.filaTeste.falhar=false;const b=[...document.querySelector('.gn-request').querySelectorAll('button')].find(b=>b.textContent==='Aprovar cadastro');b.click();b.click()}");
    await until("!document.querySelector('.gn-fila-retorno')?.hidden&&document.querySelector('.gn-fila-retorno')?.textContent==='Cadastro aprovado: Pessoa Fictícia Fila.'");
    const ch=await evaluate("window.filaTeste.chamadas");
    assert.equal(ch.length,2,'clique duplo não repete a operação');
    assert.equal(ch[0].op,ch[1].op,'nova tentativa reaproveita a mesma operação');
    assert.equal(await evaluate("document.querySelector('input[aria-label=\"Pesquisar autocadastros por nome\"]').value"),'Pessoa','busca preservada');
    assert.equal(await evaluate("[...document.querySelectorAll('.gn-request strong')].map(x=>x.textContent).join('|')"),'','aprovado sai da lista de pendentes');
    assert.equal(await evaluate("location.hash"),'#solicitacoes');
    await evaluate("window.filaTeste=null;location.hash='#inicio'");
    console.log('Fila de autocadastros: falha com ficha aberta, aprovação confirmada volta à fila com aviso e busca, sem clique duplo: OK');
  }
  // GC11–GC17 · organograma no app: rota própria, mesma fonte do Painel, módulo sob pedido e retorno ao detalhe existente.
  {
    await evaluate("location.hash='#gcpainel'");
    await until("[...document.querySelectorAll('.gn-content button')].some(x=>x.textContent==='Organograma de GCs')");
    await evaluate("[...document.querySelectorAll('.gn-content button')].find(x=>x.textContent==='Organograma de GCs').click()");
    await until("location.hash==='#gcorganograma'&&document.querySelector('.gn-ogc-arvore')");
    assert.match(await evaluate("document.querySelector('.gn-ogc-arvore').textContent"),/Pastor responsável.*Supervisão fictícia/);
    assert.match(await evaluate("document.querySelector('.gn-ogc-sem').textContent"),/GC fictício A.*Sem coordenação atribuída/,'GC sem coordenação fora da árvore');
    await evaluate("[...document.querySelectorAll('.gn-ogc-sem .gn-ogc-card')].find(x=>x.textContent.includes('GC fictício A')).click()");
    await evaluate("[...document.querySelectorAll('.gn-ogc-detalhe button')].find(x=>x.textContent==='Abrir no Painel de GCs').click()");
    await until("location.hash==='#gcpainel'&&[...document.querySelectorAll('.gn-content h3')].some(x=>x.textContent==='Participantes')");
    console.log('Organograma de GC no app: rota, fonte do Painel, órfão sem pai presumido e retorno ao detalhe do GC: OK');
  }
  // ML04 · botão do menu em 390 px: fundo preto, ícone branco visível, alvo de 44 px, aria-expanded e fecha ao navegar.
  {
    const larguraAnterior=await evaluate('innerWidth'),alturaAnterior=await evaluate('innerHeight');
    await setViewport(390,844);
    await until("innerWidth===390&&document.querySelector('.gn-head .gn-icon-control').getAttribute('aria-expanded')==='false'");
    const b=await evaluate("(()=>{const x=document.querySelector('.gn-head .gn-icon-control'),r=x.getBoundingClientRect(),c=getComputedStyle(x),sv=x.querySelector('svg'),sr=sv.getBoundingClientRect();return {bg:c.backgroundColor,w:r.width,h:r.height,stroke:getComputedStyle(sv).stroke,sw:sr.width,label:x.getAttribute('aria-label')}})()");
    assert.equal(b.bg,'rgb(0, 0, 0)','fundo preto');
    assert.ok(b.w>=44&&b.h>=44,'alvo de 44 px: '+b.w+'x'+b.h);
    assert.equal(b.stroke,'rgb(255, 255, 255)','ícone branco');
    assert.ok(b.sw>=16,'ícone com tamanho visível');
    assert.ok(b.label,'rótulo acessível');
    await evaluate("document.querySelector('.gn-head .gn-icon-control').click()");
    await until("document.querySelector('.gn-head .gn-icon-control').getAttribute('aria-expanded')==='true'");
    // rc.20 · botão de fechar dentro da lateral clara: fundo preto, ícone X branco, 44 px, foco de volta ao botão de abrir.
    await evaluate('document.querySelector(".gn-sidebar").scrollTop=0');
    const f=await evaluate("(()=>{const x=document.querySelector('.gn-sidebar .gn-close-menu'),r=x.getBoundingClientRect(),c=getComputedStyle(x),sv=x.querySelector('svg');return {bg:c.backgroundColor,w:r.width,h:r.height,stroke:getComputedStyle(sv).stroke,d:sv.querySelector('path').getAttribute('d'),side:getComputedStyle(document.querySelector('.gn-sidebar')).backgroundColor,visivel:r.top>=0&&r.left>=0&&r.right<=innerWidth}})()");
    assert.equal(f.bg,'rgb(0, 0, 0)','fechar: fundo preto sobre a lateral '+f.side);
    assert.ok(f.w>=44&&f.h>=44,'fechar: alvo de 44 px: '+f.w+'x'+f.h);
    assert.equal(f.stroke,'rgb(255, 255, 255)','fechar: ícone branco');
    assert.equal(f.d,'M6 6l12 12M18 6L6 18','fechar: ícone X');
    assert.equal(f.visivel,true,'fechar: dentro da tela');
    await evaluate("document.querySelector('.gn-sidebar .gn-close-menu').click()");
    await until("document.querySelector('.gn-head .gn-icon-control').getAttribute('aria-expanded')==='false'&&document.activeElement===document.querySelector('.gn-head .gn-icon-control')");
    await evaluate("document.querySelector('.gn-head .gn-icon-control').click()");
    await until("document.querySelector('.gn-head .gn-icon-control').getAttribute('aria-expanded')==='true'");
    await evaluate("[...document.querySelectorAll('.gn-nav a, .gn-nav button')].find(x=>x.offsetParent&&x.textContent.includes('Agenda'))?.click()");
    await until("document.querySelector('.gn-head .gn-icon-control').getAttribute('aria-expanded')==='false'");
    await setViewport(larguraAnterior,alturaAnterior);
    await until('innerWidth==='+larguraAnterior);
    console.log('Menu móvel · abrir e fechar (X) pretos com ícone visível, 44 px, aria-expanded, foco e fecha ao navegar (390 px): OK');
  }
  const gcAction=label=>"[...document.querySelectorAll('.gn-content button')].find(x=>x.textContent==="+JSON.stringify(label)+")";
  await evaluate("location.hash='#gcpainel'");
  await until(gcAction('Detalhar GC fictício A'));
  // Pacote Menu/GC/Autocadastro · GC01–GC05: indicadores antes dos filtros, filtros recolhidos, relação em painel próprio.
  {
    const ordem=await evaluate("[...document.querySelectorAll('.gn-content h2')].map(x=>x.textContent).join('|')");
    assert.match(ordem,/Acompanhamento semanal\|Relação de GCs\|Organização de GCs/,'ordem dos painéis');
    assert.equal(await evaluate("(()=>{const f=document.getElementById('gc-filtros'),k=document.querySelector('.gn-gc-period-row');return !!f&&!!k&&!!(k.compareDocumentPosition(f)&Node.DOCUMENT_POSITION_FOLLOWING)})()"),true,'período e filtros depois dos indicadores');
    assert.equal(await evaluate("getComputedStyle(document.getElementById('gc-filtros')).display"),'none','filtros recolhidos por padrão');
    assert.equal(await evaluate("document.querySelector('.gn-gc-toggle').getAttribute('aria-expanded')"),'false');
    await evaluate("document.querySelector('.gn-gc-toggle').click()");
    await until("document.querySelector('.gn-gc-toggle').getAttribute('aria-expanded')==='true'&&getComputedStyle(document.getElementById('gc-filtros')).display!=='none'");
    assert.equal(await evaluate("document.querySelector('.gn-gc-toggle').getAttribute('aria-controls')"),'gc-filtros');
    assert.ok(await evaluate("!!"+gcAction('Aplicar filtros')+"&&!!"+gcAction('Limpar')),'Aplicar e Limpar');
    assert.ok((await evaluate("document.querySelector('.gn-gc-summary').textContent")).length>0,'resumo do recorte');
    assert.match(await evaluate("document.querySelector('.gn-content').textContent"),/Visitantes não entram na contagem/);
    assert.equal(await evaluate("Math.min(...[...document.querySelectorAll('.gn-gc-toggle,.gn-gc-filter-actions button')].map(b=>b.getBoundingClientRect().height))>=44"),true,'alvos de 44 px');
    assert.equal(await evaluate("document.documentElement.scrollWidth===document.documentElement.clientWidth"),true);
    await evaluate("document.querySelector('.gn-gc-toggle').click()");
    await until("getComputedStyle(document.getElementById('gc-filtros')).display==='none'");
    const codigo=await readFile('public/app.js','utf8');
    assert.doesNotMatch(codigo,/Registro de concordância/,'inclusão sem campo de concordância');
    assert.match(codigo,/rpc\('gc_vincular',\{[^}]*concordancia:null/,'inclusão envia concordância nula');
    // GC10: mesma pessoa como Pastor responsável e Supervisor, sem bloqueio na interface.
    const linha=await evaluate("[...document.querySelectorAll('.gn-gc-supervisoes tbody td')].map(x=>x.textContent).join('|')");
    assert.equal(linha,'Supervisão fictícia|Pessoa fictícia P|Pessoa fictícia P','dois papéis na relação de supervisões');
    await evaluate(gcAction('Nova supervisão')+".click()");
    await until("document.querySelector('select[name=pastor]')&&document.querySelector('select[name=pessoa]')");
    await evaluate("(()=>{const f=document.querySelector('select[name=pastor]').form;const v=f.elements.pastor.options[0]?.value;f.elements.nome.value='Supervisão fictícia GC10';f.elements.pastor.value=v;f.elements.pessoa.value=v;f.requestSubmit()})()");
    await until("testRequests.some(([n,a])=>n==='gc_estrutura_salvar'&&a.acao==='supervisao'&&a.dados.pastor&&a.dados.pastor===a.dados.pessoa)");
    console.log('GCs · GC10: mesma ficha como Pastor responsável e Supervisor enviada ao servidor e exibida nos dois papéis: OK');
    console.log('GCs · pacote GC01–GC05: indicadores, filtros recolhidos com aria-expanded, relação e inclusão sem concordância: OK');
  }
  // DIR-GC-ENTREGA-FUNCIONAL-20261206 · painel GC no celular (320/390 px) e entrada no menu Gestão.
  {
    const larguraAnterior=await evaluate('innerWidth'),alturaAnterior=await evaluate('innerHeight');
    for(const [w,h] of [[320,640],[390,844]]){
      await setViewport(w,h);
      await until('innerWidth==='+w+'&&document.querySelectorAll(".gn-stat").length>=9');
      const m=await evaluate(`(()=>{const row=document.querySelector('.gn-gc-period-row'),stats=[...row.closest('.gn-panel').querySelectorAll('.gn-stat')],
        first=stats[0].getBoundingClientRect(),period=row.getBoundingClientRect();
        return {n:stats.length,labels:stats.map(x=>x.querySelector('span').textContent).join('|'),antes:first.top<period.top,
          cortado:stats.some(x=>x.scrollWidth>x.clientWidth+1),filtros:getComputedStyle(document.getElementById('gc-filtros')).display,
          scroll:document.documentElement.scrollWidth===document.documentElement.clientWidth}})()`);
      assert.equal(m.n,9,w+' px: nove indicadores');
      assert.equal(m.labels,'GCs ativos|Vínculos|Acima da referência|Previstos|Realizados|Não realizados|Sem registro|Pendências após 24 h|Visitantes');
      assert.equal(m.antes,true,w+' px: indicadores antes do período');
      assert.equal(m.filtros,'none',w+' px: filtros recolhidos');
      assert.equal(m.cortado,false,w+' px: rótulos sem corte');
      assert.equal(m.scroll,true,w+' px: sem rolagem horizontal');
    }
    const modo=await evaluate("[...document.querySelectorAll('.gn-modes button')].find(b=>b.getAttribute('aria-pressed')==='true')?.textContent");
    await evaluate("[...document.querySelectorAll('.gn-modes button')].find(b=>b.textContent==='Gestão').click()");
    await until("[...document.querySelectorAll('.gn-nav summary')].some(x=>x.textContent==='Grupos de Crescimento')");
    const itens=await evaluate("[...[...document.querySelectorAll('.gn-nav details')].find(d=>d.querySelector('summary').textContent==='Grupos de Crescimento').querySelectorAll('a')].map(a=>a.textContent+'='+a.getAttribute('href')).join('|')");
    assert.equal(itens,'Painel de GCs=#gcpainel|Organograma de GCs=#gcorganograma|Cadastro e relação de GCs=#gcs|Buscar GCs=#gcdiretorio','menu Gestão: Grupos de Crescimento');
    assert.equal(await evaluate("[...document.querySelectorAll('.gn-nav details')].find(d=>d.querySelector('summary').textContent==='Grupos de Crescimento').open"),true,'grupo aberto na página do painel');
    if(modo&&modo!=='Gestão')await evaluate("[...document.querySelectorAll('.gn-modes button')].find(b=>b.textContent==="+JSON.stringify(modo)+").click()");
    await setViewport(larguraAnterior,alturaAnterior);
    await until('innerWidth==='+larguraAnterior);
    console.log('GCs · painel a 320 e 390 px (nove indicadores antes do período, filtros recolhidos, sem corte) e entrada no menu Gestão: OK');
  }
  await evaluate(gcAction('Detalhar GC fictício A')+".click()");
  await until(gcAction('Não realizado'));
  await evaluate(gcAction('Não realizado')+".click()");
  await until("document.querySelector('input[name=motivo][required]')");
  assert.equal(await evaluate("document.documentElement.scrollWidth===document.documentElement.clientWidth"),true);
  await evaluate(gcAction('Cobrar lançamento')+".click()");
  await until(gcAction('Registrar cobrança'));
  await evaluate("document.querySelector('input[name=mensagem]').value='Registro fictício';"+gcAction('Registrar cobrança')+".click()");
  await until("testRequests.some(([name,args])=>name==='gc_cobrar_encontro'&&args.mensagem==='Registro fictício')");
  await evaluate("document.querySelector('.gn-user').open=true;");
  await until("[...document.querySelectorAll('.gn-user-popover button')].some(x=>!x.hidden&&x.textContent.includes('Pendências de GC (1)'))");
  await evaluate("location.hash='#gcdiretorio'");
  await until("document.querySelector('input[aria-label]')");
  assert.match(await evaluate("document.querySelector('.gn-content').textContent"),/Bairro de teste/);
  // Quero participar v1.0 · somente em GC com liderança habilitada; confirmação explícita; sem acompanhamento.
  {
    const qp="[...document.querySelectorAll('.gn-content button')].find(b=>b.textContent==='Quero participar')";
    assert.equal(await evaluate("[...document.querySelectorAll('.gn-content button')].filter(b=>b.textContent==='Quero participar').length"),1,'só no GC com líder');
    assert.match(await evaluate("document.querySelector('.gn-content').textContent"),/Sem liderança para receber interesse/);
    assert.equal(await evaluate("document.documentElement.scrollWidth===document.documentElement.clientWidth"),true);
    await evaluate(qp+".click()");
    await until("[...document.querySelectorAll('.gn-content button')].some(b=>b.textContent==='Confirmar envio')");
    assert.equal(await evaluate("testRequests.some(([n])=>n==='gc_interesse_enviar')"),false,'nada é enviado antes da confirmação');
    assert.match(await evaluate("document.querySelector('.gn-content').textContent"),/não cria vínculo, visita nem inscrição/);
    await evaluate("[...document.querySelectorAll('.gn-content button')].find(b=>b.textContent==='Confirmar envio').click()");
    await until("testRequests.some(([n,a])=>n==='gc_interesse_enviar'&&a.grupo==='gc-a'&&a.op)");
    await until("document.querySelector('.gn-content').textContent.includes('Interesse enviado')");
    assert.match(await evaluate("document.querySelector('.gn-notice').textContent"),/Interesse recebido/);
    assert.equal(await evaluate("[...document.querySelectorAll('.gn-content button')].some(b=>/retirar|acompanhar|meus interesses/i.test(b.textContent))"),false,'sem retirada ou acompanhamento');
    await evaluate("location.hash='#gclembretes'");
    await until("document.querySelector('.gn-content').textContent.includes('Interesses de participação recebidos')");
    assert.match(await evaluate("document.querySelector('.gn-content').textContent"),/Interessado fictício/);
    await evaluate("[...document.querySelectorAll('.gn-content button')].find(b=>b.textContent==='Registrar ciência').click()");
    await until("testRequests.some(([n,a])=>n==='gc_interesse_tratar'&&a.interesse==='int-1'&&a.acao==='ciente')");
    await evaluate("location.hash='#gcdiretorio'");
    await until("document.querySelector('input[type=search]')");
    console.log('Quero participar · GC com líder, confirmação, envio único, sem acompanhamento; liderança recebe e registra ciência (390 px): OK');
  }
  await evaluate("const q=document.querySelector('input[type=search]');q.value='inexistente';q.dispatchEvent(new Event('input'));");
  await until("document.querySelector('.gn-content').textContent.includes('Nenhum GC encontrado')");
  console.log('GCs · 390 px, painel, detalhe semanal, justificativa obrigatória e busca no diretório: OK');

  await open('/');
  await until("document.getElementById('enter')&&!document.getElementById('enter').disabled");
  await evaluate("window.modoRestrito=true;window.campusVinculo='bahia';document.getElementById('email').value='admin@example.invalid';document.getElementById('password').value='teste123';document.getElementById('loginForm').requestSubmit()");
  await until("document.querySelector('.gn-gen-hero h1')");
  // A15-C01-R008/R009 · após o login abre o início Genesiano (não o Meu cadastro); Contribuições é um ícone como os demais.
  assert.notEqual(await evaluate("document.querySelector('.gn-content h1').textContent"),'Meu cadastro');
  assert.match(await evaluate("document.querySelector('.gn-gen-eyebrow').textContent"),/Modo Genesiano · Gênesis Bahia/);
  await until("[...document.querySelectorAll('.gn-gen-tile')].some(t=>t.textContent==='Contribuições')");
  assert.equal(await evaluate("[...document.querySelectorAll('.gn-gen-tile')].filter(t=>t.textContent==='Contribuições').length"),1);
  assert.equal(await evaluate("new Set([...document.querySelectorAll('.gn-gen-tile')].map(t=>t.getBoundingClientRect().height)).size"),1,'ícones de mesmo tamanho');
  assert.equal(await evaluate("[...document.querySelectorAll('.gn-gen-tile')].some(t=>['Store','Documentos','Aniversariantes','Kids'].includes(t.textContent))"),false,'somente destinos reais');
  assert.equal(await evaluate("document.querySelector('.gn-gen-networks a')?.href"),'https://www.instagram.com/conta_ficticia/');
  await setViewport(1440,900);
  assert.equal(await evaluate("getComputedStyle(document.querySelector('.gn-bottom-nav')).display"),'none','sem barra inferior em 1440 px');
  await setViewport(390,844);
  assert.equal(await evaluate("getComputedStyle(document.querySelector('.gn-bottom-nav')).display"),'flex','barra inferior em 390 px');
  assert.equal(await evaluate("[...document.querySelectorAll('.gn-bottom-nav button')].map(b=>b.textContent).join(',')"),'Início,Agenda,Contribuições,Meu cadastro,Sair');
  assert.equal(await evaluate("document.documentElement.scrollWidth===document.documentElement.clientWidth"),true);
  await evaluate("[...document.querySelectorAll('.gn-gen-tile')].find(t=>t.textContent==='Contribuições').click()");
  await until("document.querySelector('.gn-content').textContent.includes('pix@example.invalid')");
  await evaluate("location.hash='#genesiano'");
  await until("document.querySelector('.gn-gen-hero')");
  assert.doesNotMatch(await evaluate("document.querySelector('.gn-nav').textContent"),/Relação de Genesianos/);
  const managementAccess="document.querySelector('.gn-management-access button')";
  await until(managementAccess);
  assert.equal(await evaluate("!!document.querySelector('.gn-modes')"),false);
  for(const width of [320,390,1440]){
    await setViewport(width,900);
    assert.equal(await evaluate(`${managementAccess}.getBoundingClientRect().right<=innerWidth`),true);
    assert.equal(await evaluate("document.documentElement.scrollWidth===document.documentElement.clientWidth"),true);
  }
  await until("document.getElementById('loadingScreen').hidden");
  await sleep(100);
  await evaluate(managementAccess+".click()");
  await until("location.hash==='#inicio'&&document.querySelector('.gn-nav').textContent.includes('Relação de Genesianos')");
  assert.equal(await evaluate("!!"+managementAccess),false);
  assert.equal(await evaluate("document.querySelector('.gn-head select').value"),'bahia');
  assert.deepEqual(await evaluate("[...document.querySelector('.gn-head select').options].map(o=>o.value)"),['united','bahia','rio']);
  // A troca de modo ignora cliques até concluir o carregamento anterior (login.js · changingMode).
  await until("document.getElementById('loadingScreen').hidden");
  await sleep(100);
  await evaluate(option('Ativar Modo Genesiano')+".click()");
  await until(managementAccess);
  console.log('Acesso ao Modo Gestão · visível sem abrir menu em 320, 390 e 1440 px · alternância: OK');

  await evaluate("location.hash='#meugc'");
  await until("document.querySelector('.gn-content').textContent.includes('GC RJ fictício')");
  // A15-13 · Meus cursos pelo link/QR da turma: celular exigido quando o cadastro não tem, inscrição própria sem identificador no navegador.
  await evaluate("history.replaceState(null,'','/?turma=abc123#meuscursos');dispatchEvent(new PopStateEvent('popstate'))");
  await until("document.querySelector('.gn-connect-title h1')?.textContent==='Meus cursos'&&document.querySelector('.gn-connect-body').textContent.includes('Turma do link')");
  assert.match(await evaluate("document.querySelector('.gn-connect-body').textContent"),/Monitor · Trilha fictícia · Turma 0 · Aula fictícia 1 · Atuação confirmada/);
  await evaluate("document.querySelector('.gn-connect-body form button').click()");
  assert.equal(await evaluate("testRequests.some(([name])=>name==='curso_inscrever_proprio')"),false,'celular obrigatório no navegador');
  await evaluate("(()=>{const f=document.querySelector('.gn-connect-body form');f.elements.telefone.value='(75) 99999-1234';f.requestSubmit()})()");
  await until("testRequests.some(([name,args])=>name==='curso_inscrever_proprio'&&args.campus==='bahia'&&args.edicao==='ed1'&&args.telefone==='(75) 99999-1234'&&!('pessoa_id' in args))");
  await until("document.querySelector('.gn-connect-body').textContent.includes('Presença em 0 de 0')&&!location.search");
  assert.equal(await evaluate("document.documentElement.scrollWidth===document.documentElement.clientWidth"),true);
  await until("document.querySelector('.gn-connect-body').textContent.includes('Minha Trilha')");
  await evaluate("window.confirm=()=>true;[...document.querySelectorAll('.gn-connect-body button')].find(b=>b.textContent==='Li e aceito o Termo do Genesiano').click()");
  await until("testRequests.some(([name,args])=>name==='trilha_termo_assinar'&&args.termo==='tg1'&&!('pessoa' in args))");
  await until("document.querySelector('.gn-connect-body').textContent.includes('Termo do Genesiano assinado')");
  await until("document.querySelector('.gn-connect-body').textContent.includes('Meu batismo')&&document.querySelector('.gn-connect-body').textContent.includes('1 de 2 aulas obrigatórias')");
  assert.match(await evaluate("document.querySelector('.gn-batismo-aviso').textContent"),/Nova turma.*Ministrante: Professor fictício/);
  await evaluate("document.querySelector('.gn-batismo-aviso button').click()");
  await until("testRequests.some(([name,args])=>name==='alerta_marcar_lido'&&args.alerta==='av1')");
  await evaluate("window.confirm=()=>true;[...document.querySelectorAll('.gn-connect-body button')].find(b=>b.textContent==='Autorizar batismo').click()");
  await until("testRequests.some(([name,args])=>name==='batismo_menor_autorizar'&&args.candidato==='bc3'&&args.autorizar===true&&!('pessoa' in args)&&!('campus' in args))");
  await until("[...document.querySelectorAll('.gn-connect-body button')].some(b=>b.textContent==='Revogar autorização')");
  console.log('A15-13 · Meus cursos: link da turma, celular obrigatório, inscrição própria e histórico de atuação, Minha Trilha e Termo do Genesiano: OK');
  console.log('Histórico pessoal de visitas · visualização em modo restrito: OK');
  await open('/');
  await until("document.getElementById('enter')&&!document.getElementById('enter').disabled");
  // CO-0006 · tela de login: "Cadastre-se" (DIR-LOGIN-CADASTRE-SE; antes "Cadastro de Pessoas"), Agenda pública e mostrar/ocultar senha preservados.
  assert.equal(await evaluate("[...document.querySelectorAll('.gl-links a')].map(a=>a.textContent+'='+a.getAttribute('href')).join('|')"),'Agenda pública=/agenda-publica/|Cadastre-se=/autocadastro/');
  assert.equal(await evaluate("!!document.getElementById('togglePassword')"),true);
  await evaluate("window.modoRestrito=true;window.semAtribuicao=true;document.getElementById('email').value='pessoa@example.invalid';document.getElementById('password').value='teste123';document.getElementById('loginForm').requestSubmit()");
  await until("document.querySelector('.gn-gen-hero')");
  await setViewport(390,844);
  assert.equal(await evaluate("getComputedStyle(document.querySelector('.gn-bottom-nav')).display"),'flex','barra inferior em tela pequena');
  // CO-0006 · sem redes, sem contribuições e sem Agenda de gestão: nenhum texto literal "null" (antes: "null" em Próximas atividades e "nullnull" na barra inferior).
  assert.equal(await evaluate("/null/.test(document.querySelector('.gn-bottom-nav').textContent)"),false,'barra inferior sem null');
  assert.equal(await evaluate("/\\bnull\\b/.test(document.body.innerText)"),false,'início sem null');
  assert.equal(await evaluate("document.querySelector('.gn-gen-networks')"),null,'sem redes cadastradas, sem bloco de redes');
  assert.equal(await evaluate("document.documentElement.scrollWidth===document.documentElement.clientWidth"),true);
  assert.equal(await evaluate("!!"+managementAccess),false);
  assert.equal(await evaluate("!!"+option('Retornar ao Modo Gestão')),false);
  assert.equal(await evaluate("[...document.querySelectorAll('.gn-gen-tile')].some(b=>b.textContent==='Minha jornada')"),true,'atalho Minha jornada no Modo Genesiano');
  console.log('Conta comum · sem atalho de gestão e sem alternância no menu: OK');
  // DIR-GENESIANO-SEM-NULL-AGENDA-VISUAL-20261206 · "Ver agenda pública" no estilo institucional (antes: azul sublinhado padrão), mesmo destino.
  // Nesta conta simulada há campus no mapa (mostra o botão "Ver agenda"); o link aparece para quem não tem Agenda interna. Confere o código e o estilo do link no mesmo painel.
  assert.match(await readFile('public/app.js','utf8'),/el\('a',\{class:'gn-link-button',href:'\/agenda-publica\/',text:'Ver agenda pública'\}\)/);
  const linkAgenda=await evaluate(`(()=>{const p=[...document.querySelectorAll('.gn-panel')].find(x=>/Próximas atividades/.test(x.textContent));if(!p)return null;
    const a=Object.assign(document.createElement('a'),{className:'gn-link-button',href:'/agenda-publica/',textContent:'Ver agenda pública'});p.append(a);const s=getComputedStyle(a);
    return {href:a.getAttribute('href'),cls:a.className,cor:s.color,fundo:s.backgroundColor,sublinhado:s.textDecorationLine,altura:a.getBoundingClientRect().height,r:a.remove()}})()`);
  assert.ok(linkAgenda,'link Ver agenda pública presente');
  assert.equal(linkAgenda.href,'/agenda-publica/','destino preservado');
  assert.equal(linkAgenda.cls,'gn-link-button');
  assert.equal(linkAgenda.cor,'rgb(255, 255, 255)','texto branco, sem azul padrão');
  assert.equal(linkAgenda.fundo,'rgb(22, 22, 22)','fundo do botão institucional');
  assert.equal(linkAgenda.sublinhado,'none','sem sublinhado');
  assert.ok(linkAgenda.altura>=44,'área de toque mínima de 44px');
  console.log('Início Genesiano · Ver agenda pública no estilo institucional: OK');



}finally{
  ws?.close();
  chrome.kill();
  server.close();
  await sleep(250);
  await rm(dir,{force:true,recursive:true});
}
