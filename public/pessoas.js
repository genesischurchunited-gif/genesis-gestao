'use strict';

window.GenesisPessoas = (() => {
  const campuses = {
    bahia: 'Gênesis Bahia',
    rio: 'Gênesis Rio de Janeiro',
    buenos_aires: 'Gênesis Argentina',
    paraguai: 'Gênesis Paraguai'
  };
  const professions = ['Administrador', 'Arquiteto', 'Bombeiro Militar', 'Enfermeiro',
    'Engenheiro Civil', 'Engenheiro Químico', 'Estudante', 'Fisioterapeuta', 'Forças Armadas',
    'Funcionário público', 'Médico', 'Polícia Militar', 'Professor', 'Químico', 'Outros'];
  const origins = ['Convite de familiar', 'Convite de amigo', 'Grupo de Crescimento', 'Instagram',
    'Outras redes sociais', 'Evento da Gênesis', 'Passou em frente à igreja', 'Indicação de outra igreja', 'Outro motivo'];
  const civil = [['','Selecione'],['solteiro','Solteiro(a)'],['casado','Casado(a)'],
    ['divorciado','Divorciado(a)'],['viuvo','Viúvo(a)'],['outro','Outro'],['nao_informado','Não informado']];
  const schooling = ['Educação infantil', 'Fundamental incompleto', 'Fundamental completo',
    'Médio incompleto', 'Médio completo', 'Técnico', 'Superior incompleto', 'Superior completo',
    'Especialização', 'Mestrado', 'Doutorado', 'Não informado'];

  function element(tag, value, attributes = {}) {
    const node = document.createElement(tag);
    if (value) node.textContent = value;
    for (const [key, val] of Object.entries(attributes)) node.setAttribute(key, val);
    return node;
  }

  function button(text, action) {
    const node = element('button', text, { type: 'button' });
    node.addEventListener('click', action);
    return node;
  }

  function field(label, name, type = 'text', attributes = {}, options = []) {
    const group = element('label', label);
    const input = element(type === 'select' ? 'select' : 'input', '', { name, ...attributes });
    if (type !== 'select') input.type = type;
    for (const option of options) {
      const [value, title] = Array.isArray(option) ? option : [option, option];
      input.append(element('option', title, { value }));
    }
    group.append(input);
    return group;
  }

  function check(label, name) {
    const group = element('label', '', { class: 'gp-check' });
    group.append(element('input', '', { name, type: 'checkbox', required: '' }), document.createTextNode(label));
    return group;
  }

  function isMinor(value) {
    if (!value) return false;
    const [year, month, day] = value.split('-').map(Number);
    const now = new Date();
    return new Date(year + 18, month - 1, day) > new Date(now.getFullYear(), now.getMonth(), now.getDate());
  }

  function savedProfessions(data) {
    if (Array.isArray(data.profissoes)) return data.profissoes;
    if (!data.profissao) return [];
    const parts = data.profissao.split(',').map(name => name.trim());
    return parts.every(name => professions.includes(name)) ? [...new Set(parts)] : [data.profissao];
  }

  function professionPicker(initial=[]){
    const professionsBox = element('fieldset', '', { class: 'gp-professions' });
    const chosen = new Set(initial);
    const dropdown = element('details', '', { class: 'gp-profession-picker' });
    const searchField = field('Pesquisar profissão', '', 'search', { autocomplete: 'off' });
    const search = searchField.querySelector('input');
    search.removeAttribute('name');
    const selectionField = field('Profissão', '', 'select');
    const selection = selectionField.querySelector('select');
    selection.removeAttribute('name');
    const selected = element('ul', '', { class: 'gp-selected-professions', 'aria-label': 'Profissões selecionadas' });
    const status = element('p', '', { role: 'status' });
    const normalize = value => value.toLocaleLowerCase('pt-BR').normalize('NFD').replace(/\p{Diacritic}/gu, '');
    const add = button('Adicionar profissão', () => {
      if (!selection.value || chosen.has(selection.value)) return;
      chosen.add(selection.value);
      status.textContent = selection.value + ' adicionada.';
      search.value = '';
      drawProfessions();
      dropdown.open = false;
      dropdown.querySelector('summary').focus();
    });
    function filterProfessions() {
      const term = normalize(search.value.trim());
      selection.replaceChildren(element('option', 'Selecione', { value: '' }), ...professions
        .filter(name => !chosen.has(name) && normalize(name).includes(term))
        .map(name => element('option', name, { value: name })));
      add.disabled = true;
      if (selection.options.length === 1) status.textContent = 'Nenhuma profissão encontrada.';
      else if (status.textContent === 'Nenhuma profissão encontrada.') status.textContent = '';
    }
    function drawProfessions() {
      selected.replaceChildren(...Array.from(chosen, name => {
        const item = element('li');
        const remove = button('Remover', () => {
          chosen.delete(name);
          status.textContent = name + ' removida.';
          drawProfessions();
          dropdown.querySelector('summary').focus();
        });
        remove.setAttribute('aria-label', 'Remover ' + name);
        item.append(element('span', name), remove);
        return item;
      }));
      selected.hidden = !chosen.size;
      filterProfessions();
    }
    search.addEventListener('input', filterProfessions);
    search.addEventListener('keydown', event => {
      if (event.key === 'Enter') { event.preventDefault(); selection.focus(); }
    });
    selection.addEventListener('change', () => { add.disabled = !selection.value; });
    dropdown.append(element('summary', 'Adicionar profissão'), searchField, selectionField, add);
    professionsBox.append(element('legend', 'Profissões'), dropdown, selected, status);
    drawProfessions();

    return {box:professionsBox, chosen};
  }

  function aptitudePicker(catalog) {
    const box = element('div', '', { class: 'gp-aptid' });
    const dropdown = element('details', '', { class: 'gp-aptid-dropdown' });
    const trigger = element('summary', 'Selecione as aptidões');
    const panel = element('div', '', { class: 'gp-aptid-panel' });
    const options = element('div', '', { class: 'gp-aptid-options' });
    const search = element('input', '', { type: 'search', 'aria-label': 'Buscar aptidão', placeholder: 'Buscar aptidão', autocomplete: 'off' });
    const count = element('p', '0 selecionadas', { role: 'status' });
    const selected = element('ul', '', { 'aria-label': 'Aptidões selecionadas' });
    selected.hidden = true;
    const empty = element('p', 'Nenhuma aptidão encontrada.', { hidden: '' });
    const choices = new Map();
    const groups = new Map();
    const normalize = text => text.toLocaleLowerCase('pt-BR').normalize('NFD').replace(/\p{Diacritic}/gu, '');

    function update() {
      const picked = [...choices.values()].filter(({ input }) => input.checked);
      count.textContent = picked.length === 1 ? '1 selecionada' : picked.length + ' selecionadas';
      selected.hidden = picked.length === 0;
      selected.replaceChildren(...picked.map(({ input, name }) => {
        const row = element('li');
        const remove = button('Remover', () => {
          input.checked = false;
          update();
          trigger.focus();
        });
        remove.setAttribute('aria-label', 'Remover ' + name);
        row.append(element('span', name), remove);
        return row;
      }));
    }
    for (const { id, nome, categoria } of catalog) {
      if (!groups.has(categoria)) {
        const group = element('div', '', { role: 'group', 'aria-label': categoria });
        group.append(element('p', categoria, { class: 'gp-aptid-category' }));
        groups.set(categoria, group);
        options.append(group);
      }
      const input = element('input', '', { type: 'checkbox' });
      const label = element('label');
      label.append(input, element('span', nome));
      input.addEventListener('change', update);
      const group = groups.get(categoria);
      group.append(label);
      choices.set(id, { input, label, name: nome, group, key: normalize(nome + ' ' + categoria) });
    }
    dropdown.addEventListener('keydown', event => {
      if (event.key === 'Escape' && dropdown.open) {
        event.preventDefault();
        dropdown.open = false;
        trigger.focus();
      }
      if (event.target === search && event.key === 'Enter') event.preventDefault();
    });
    search.addEventListener('input', () => {
      const term = normalize(search.value.trim());
      const visible = new Set();
      for (const { label, group, key } of choices.values()) {
        label.hidden = !key.includes(term);
        if (!label.hidden) visible.add(group);
      }
      for (const group of groups.values()) group.hidden = !visible.has(group);
      empty.hidden = visible.size > 0;
      options.scrollTop = 0;
    });
    panel.append(search, empty, options);
    dropdown.append(trigger, panel);
    box.append(dropdown, count, selected);
    return {
      box,
      close: () => { dropdown.open = false; },
      ids: () => [...choices].filter(([, { input }]) => input.checked).map(([id]) => id).sort(),
      labels: () => [...choices.values()].filter(({ input }) => input.checked).map(({ name }) => name)
    };
  }

  function wizard(root, { terms, people, country, accountEmail, suggestFamily, aptitudeCatalog, submit }) {
    const administrative = Array.isArray(people);
    const aptitudes = !administrative && Array.isArray(aptitudeCatalog) && aptitudeCatalog.length ? aptitudePicker(aptitudeCatalog) : null;
    const form = element('form', '', { class: 'gp-form' });
    form.noValidate = true;
    const publicRequired = administrative ? {} : { required: '' };
    const identityDocument = !administrative && country === 'BR' ? 'RG (Registro Geral)'
      : !administrative && country === 'PY' ? 'Cédula de Identidad' : 'Cédula';
    const guardian = administrative ? field('Responsável legal', 'responsavel', 'select', {},
      [['','Selecione'], ...people.map(p => [p.pessoa_id, p.nome])]) : element('p',
      'Para menor de idade, o envio deve ser feito pela conta de um responsável com cadastro aprovado neste campus.');
    const review = element('dl');
    // DIR-AUTOCADASTRO-ACEITE-E-CAMPOS-20261206: aceite em bloco visível junto ao envio, desmarcado, com acesso ao texto.
    const accept = terms ? Object.entries({ sistema: 'Privacidade e consentimento' }).map(([key, title]) => {
      const block = element('div', '', { class: 'gp-aceite' });
      const disclosure = element('details');
      disclosure.append(element('summary', 'Ler o termo: ' + title + ' · ' + terms[key].versao), element('p', terms[key].conteudo, { class: 'gp-term' }));
      block.append(element('strong', 'Aceite necessário para enviar'), disclosure, check('Li e aceito o termo de ' + title.toLowerCase() + '.', key));
      return block;
    }) : [check('Confirmei a autorização para este cadastro administrativo, inclusive a do responsável legal quando aplicável.', 'autorizado')];
    const {box:professionsBox, chosen}=professionPicker();

    const familyRelations = [['','Selecione'],'Cônjuge','Pai','Mãe','Filho(a)','Responsável legal'];
    const familyName = field('Nome do familiar', 'familiar', 'text', { maxlength: 160 });
    const relation = field('Relação familiar', 'vinculo_familiar', 'select', {}, familyRelations);
    const familyMembership = field('Familiar em Gênesis?', 'familiar_genesiano', 'select', {}, [['','Selecione'],['sim','Sim'],['nao','Não']]);
    const familyPending = field('Localizar familiar', 'familiar_registro', 'select', {},
      [['','Selecione'],['nao_registrado','Não encontrei meu familiar']]);
    const familySearch = field('Buscar familiar no campo escolhido', 'busca_familiar', 'search', {
      maxlength: 160, autocomplete: 'off', 'aria-describedby': 'gp-family-search-status'
    });
    const familyHint = element('small', '', { id: 'gp-family-search-status', role: 'status' });
    const familySuggestions = element('ul', '', { class: 'gp-family-suggestions', 'aria-label': 'Nomes sugeridos' });
    familySuggestions.hidden = true;
    const publicFamily = element('div', '', { class: 'gp-family-public' });
    publicFamily.append(familyMembership, relation, familyName, familySearch, familyHint, familySuggestions, familyPending);

    const sections = [
      ['Identificação', [
        field('Nome completo', 'nome', 'text', { required: '', maxlength: 160, minlength: 2, autocomplete: 'name' }),
        field('Data de nascimento', 'nascimento', 'date', { required: '' }),
        field('Apelido', 'apelido', 'text', { maxlength: 80 }),
        field('Sexo', 'sexo', 'select', publicRequired, [['','Selecione'],['feminino','Feminino'],['masculino','Masculino'],['nao_informado','Não informado']]),
        field('Naturalidade', 'naturalidade', 'text', { maxlength: 120 }), field('Estado civil', 'estado_civil', 'select', publicRequired, civil),
        field('Tipo de documento', 'tipo_documento', 'select', publicRequired, [['','Selecione'],'CPF','DNI',['Cédula', identityDocument],'Passaporte','Outro']),
        field('Número do documento', 'documento', 'text', { maxlength: 40, ...publicRequired })
      ]],
      ['Formação e profissões', [
        field('Escolaridade', 'escolaridade', 'select', administrative ? {} : { required: '' }, [['','Selecione'], ...schooling]),
        professionsBox, field('Outra profissão', 'profissao_outra', 'text', { maxlength: 120 })
      ]],
      ['Contato e endereço', [
        field('E-mail de contato', 'email_contato', 'email', { maxlength: 254, autocomplete: 'email' }),
        field('Celular / WhatsApp', 'whatsapp', 'tel', { maxlength: 40, autocomplete: 'tel' }),
        field('Instagram', 'instagram', 'text', { maxlength: 31, pattern: '@?[a-zA-Z0-9._]{1,30}', placeholder: '@usuario' }),
        field('País de residência', 'pais_residencia', 'select', administrative ? {} : { required: '' }, [['','Selecione'],['BR','Brasil'],['AR','Argentina'],['PY','Paraguai'],['OUTRO','Outro']]),
        field('CEP / código postal', 'cep', 'text', { maxlength: 20, autocomplete: 'postal-code', ...(administrative ? {} : { required: '' }) }),
        button('Buscar CEP brasileiro', () => lookup()),
        field('Logradouro', 'logradouro', 'text', { maxlength: 160 }),
        field('Número', 'numero', 'text', { maxlength: 30 }),
        field('Complemento', 'complemento', 'text', { maxlength: 120 }),
        field('Bairro', 'bairro', 'text', { maxlength: 120 }),
        field('Cidade', 'cidade', 'text', { maxlength: 120 }),
        field('Estado / província', 'estado', 'text', { maxlength: 120 })
      ]],
      ['Família', administrative
        ? [guardian, field('Nome de familiar', 'familiar', 'text', { maxlength: 160 }), relation]
        : [guardian, publicFamily]],
      ['Vida eclesiástica', [
        field('Como conheceu a Gênesis?', 'como_conheceu', 'select', administrative ? {} : { required: '' },
          [['','Selecione'], ...origins]),
        field('Qual motivo?', 'origem_detalhe', 'text', { maxlength: 160 }),
        field('Você já foi batizado?', 'batismo_declarado', 'select',
          { 'aria-describedby': 'gp-bapt-note', ...(administrative ? {} : { required: '' }) }, [['','Selecione'],'Sim','Não']),
        element('small', 'Considere o batismo realizado em igreja evangélica.', { id: 'gp-bapt-note' }),
        field('Igreja do batismo (se souber)', 'igreja_batismo', 'text', { maxlength: 160 }),
        field('Data do batismo (se souber)', 'data_batismo', 'date'),
        ...(administrative ? [element('p', 'O reconhecimento do batismo é registrado pela liderança.')] : [])
      ]],
      // DIR-WORSHIP-ESCALA-INTEGRADA-APTIDOES-20261206: o autocadastro não pede interesse ministerial (sem candidatura).
      // O cadastro administrativo e os registros já existentes ficam como estão.
      [administrative ? 'Aptidões e interesses' : 'Aptidões e Habilidades', [
        administrative ? field('Aptidões que deseja declarar', 'aptidoes', 'text', { maxlength: 500 })
          : aptitudes?.box ?? element('p', 'A lista de aptidões está indisponível. Você pode prosseguir sem selecionar.'),
        administrative ? field('Ministérios de interesse', 'interesses', 'text', { maxlength: 500 }) : null
      ].filter(Boolean)],
      [terms ? 'Termos e revisão' : 'Autorização e revisão', [review, ...accept]]
    ];
    const progress = element('p', '', { 'aria-live': 'polite' });
    const note = element('p', '', { role: 'status', 'aria-live': 'polite' });
    const steps = sections.map(([title, fields]) => {
      const section = element('fieldset', '', { class: 'gp-step' });
      section.append(element('legend', title), ...fields);
      return section;
    });
    const back = button('Voltar', () => showStep(step - 1));
    const next = button('Continuar', () => advance());
    const send = element('button', 'Enviar cadastro', { type: 'submit' });
    const nav = element('div', '', { class: 'gp-nav' });
    nav.append(back, next, send);
    if (!administrative) {
      back.classList.add('gp-action-secondary');
      next.classList.add('gp-action-primary');
      send.classList.add('gp-action-primary');
    }
    form.append(progress, ...steps, note, nav);
    root.replaceChildren(form);
    form.elements.pais_residencia.value = country || '';
    if (!administrative) {
      for (const group of form.querySelectorAll('label:has(input,select)')) {
        const control = group.querySelector('input,select');
        if (control.type === 'checkbox') continue;
        const marker = element('sup', '*', { class: 'gp-required-mark', 'aria-hidden': 'true' });
        group.insertBefore(marker, control);
      }
      const membership = form.elements.familiar_genesiano;
      const name = form.elements.familiar;
      const pending = form.elements.familiar_registro;
      const familyRelation = form.elements.vinculo_familiar;
      const search = form.elements.busca_familiar;
      let timer;
      let request = 0;
      const resetSuggestions = () => {
        while (pending.options.length > 2) pending.remove(2);
        familySuggestions.replaceChildren();
        familySuggestions.hidden = true;
      };
      search.addEventListener('input', () => {
        clearTimeout(timer);
        const sequence = ++request;
        resetSuggestions();
        const prefix = search.value.trim();
        if ((prefix.match(/\p{L}/gu) || []).length < 3) {
          familyHint.textContent = 'Digite pelo menos três letras do nome ou sobrenome.';
          return;
        }
        familyHint.textContent = 'Buscando…';
        timer = setTimeout(async () => {
          try {
            const result = await suggestFamily(prefix);
            if (sequence !== request) return;
            if (!result.habilitada) familyHint.textContent = 'A busca está disponível para Genesianos com ficha aprovada neste campo.';
            else if (result.aguarde) familyHint.textContent = 'Aguarde um momento para pesquisar novamente.';
            else {
              for (const person of result.nomes || []) {
                const value = 'nome:' + person;
                pending.append(element('option', person, { value }));
                const item = element('li');
                const suggestion = button(person, () => {
                  pending.value = value;
                  familySuggestions.hidden = true;
                  familyHint.textContent = 'Familiar selecionado.';
                  pending.focus();
                });
                item.append(suggestion);
                familySuggestions.append(item);
              }
              familySuggestions.hidden = familySuggestions.children.length === 0;
              familyHint.textContent = result.nomes?.length ? 'Selecione o nome na lista abaixo.' : 'Nenhum nome encontrado. Confira a grafia.';
            }
          } catch {
            if (sequence === request) familyHint.textContent = 'Busca temporariamente indisponível.';
          }
        }, 300);
      });
      const toggle = (control, visible, required = false) => {
        control.closest('label').hidden = !visible;
        control.disabled = !visible;
        control.required = visible && required;
        if (!visible) control.value = '';
      };
      let familyAccess;
      const updateFamily = async () => {
        toggle(familyRelation, Boolean(membership.value), true);
        toggle(name, membership.value === 'nao' && Boolean(familyRelation.value), true);
        const looking = membership.value === 'sim' && Boolean(familyRelation.value) && typeof suggestFamily === 'function';
        toggle(search, false);
        if (!looking) toggle(pending, false);
        familyHint.hidden = !looking;
        clearTimeout(timer);
        const sequence = ++request;
        resetSuggestions();
        if (!looking) return;
        familyHint.textContent = 'Verificando acesso à busca…';
        try {
          familyAccess ??= suggestFamily('').catch(error => { familyAccess = null; throw error; });
          const access = await familyAccess;
          if (sequence !== request) return;
          toggle(search, access.habilitada);
          toggle(pending, access.habilitada);
          familyHint.textContent = access.habilitada ? 'Digite pelo menos três letras do nome ou sobrenome.'
            : 'Você pode continuar sem localizar seu familiar. Após a aprovação do cadastro, acesse Meu cadastro para buscar seu familiar neste campo.';
        } catch {
          if (sequence === request) familyHint.textContent = 'Busca temporariamente indisponível. Você pode continuar sem selecionar um nome.';
        }
      };
      familyRelation.addEventListener('change', updateFamily);
      membership.addEventListener('change', updateFamily);
      updateFamily();
    }

    const origin = form.elements.como_conheceu;
    const originDetail = form.elements.origem_detalhe;
    const baptism = form.elements.batismo_declarado;
    const baptismDetails = [form.elements.igreja_batismo, form.elements.data_batismo];
    function updateChurchFields() {
      const other = origin.value === 'Outro motivo';
      originDetail.closest('label').hidden = !other;
      originDetail.required = other;
      if (!other) originDetail.value = '';
      for (const input of baptismDetails) {
        input.closest('label').hidden = baptism.value !== 'Sim';
        if (baptism.value !== 'Sim') input.value = '';
      }
    }
    origin.addEventListener('change', updateChurchFields);
    baptism.addEventListener('change', updateChurchFields);
    updateChurchFields();

    let step = 0;
    let attempt = null;

    async function lookup() {
      const zip = form.elements.cep.value.replace(/\D/g, '');
      if (form.elements.pais_residencia.value !== 'BR' || zip.length !== 8) {
        note.textContent = 'Selecione Brasil e informe um CEP com oito dígitos.';
        return;
      }
      note.textContent = 'Consultando CEP…';
      try {
        const response = await fetch('https://viacep.com.br/ws/' + zip + '/json/', { signal: AbortSignal.timeout(7000) });
        if (!response.ok) throw Error();
        const address = await response.json();
        if (address.erro) throw Error();
        if (form.elements.pais_residencia.value !== 'BR' || form.elements.cep.value.replace(/\D/g, '') !== zip) return;
        for (const [key, value] of Object.entries({ logradouro: address.logradouro, bairro: address.bairro, cidade: address.localidade, estado: address.uf })) {
          if (value) form.elements[key].value = value;
        }
        note.textContent = 'CEP localizado. Confira e complete o endereço.';
      } catch {
        note.textContent = 'CEP indisponível. Preencha o endereço manualmente.';
      }
    }

    function valid(index, report = true) {
      const controls = [...steps[index].querySelectorAll('input,select')];
      const phone = form.elements.whatsapp;
      phone.setCustomValidity(phone.value && !/^\d{8,15}$/.test(phone.value.replace(/\D/g, '')) ? 'Informe um número com 8 a 15 dígitos.' : '');
      const postalCode = form.elements.cep;
      const isBrazil = form.elements.pais_residencia.value === 'BR';
      postalCode.setCustomValidity(!administrative && (!postalCode.value.trim() ||
        (isBrazil && !/^[0-9]{5}-?[0-9]{3}$/.test(postalCode.value.trim())))
        ? (isBrazil ? 'Informe um CEP brasileiro válido com oito dígitos.' : 'Informe o código postal.')
        : '');
      const documentNumber = form.elements.documento;
      documentNumber.setCustomValidity(!administrative && !documentNumber.value.trim() ? 'Informe o número do documento.'
        : Boolean(documentNumber.value) !== Boolean(form.elements.tipo_documento.value) ? 'Informe o tipo e o número do documento juntos.' : '');
      const name = form.elements.familiar;
      if (!administrative) name.setCustomValidity(name.required && !name.value.trim() ? 'Informe o nome do familiar.' : '');
      const invalid = controls.find(control => {
        const hidden = control.closest('[hidden]');
        return !(hidden && hidden !== steps[index]) && !control.checkValidity();
      });
      if (!invalid) return true;
      if (report) {
        const text = invalid.name === 'sistema' ? 'Para enviar o cadastro, leia e marque o aceite do termo de privacidade.'
          : invalid.name === 'autorizado' ? 'Para salvar, confirme a autorização deste cadastro.'
          : invalid.validationMessage || 'Preencha este campo.';
        markError(invalid, text);
      }
      return false;
    }

    // Erro em texto e em vermelho junto ao campo, com foco nele; não depende só da cor e não apaga o preenchido.
    function markError(control, text) {
      clearErrors();
      const holder = control.closest('label') || control.parentElement;
      const message = element('span', 'Atenção: ' + text, { class: 'gp-erro', id: 'gp-erro-' + control.name });
      holder.classList.add('gp-invalido');
      holder.append(message);
      control.setAttribute('aria-invalid', 'true');
      control.setAttribute('aria-describedby', message.id);
      const name = (holder.firstChild?.nodeType === 3 ? holder.firstChild.textContent : '').trim();
      note.textContent = name ? 'Corrija o campo destacado: ' + name + '.' : text;
      note.classList.add('gp-falha');
      control.scrollIntoView?.({ block: 'center' });
      control.focus();
    }
    function clearErrors() {
      for (const old of form.querySelectorAll('.gp-erro')) old.remove();
      for (const old of form.querySelectorAll('.gp-invalido')) old.classList.remove('gp-invalido');
      for (const old of form.querySelectorAll('[aria-invalid]')) { old.removeAttribute('aria-invalid'); old.removeAttribute('aria-describedby'); }
      note.classList.remove('gp-falha');
    }
    form.addEventListener('input', event => { if (event.target.getAttribute('aria-invalid')) clearErrors(); });
    form.addEventListener('change', event => { if (event.target.getAttribute('aria-invalid')) clearErrors(); });

    function values() {
      const entries = new FormData(form);
      const data = Object.fromEntries(entries);
      for (const key of ['responsavel','autorizado','sistema','genesiano','busca_familiar']) delete data[key];
      if (!administrative && !data.familiar_genesiano) delete data.familiar_genesiano;
      if (data.familiar_registro?.startsWith('nome:')) {
        data.familiar = data.familiar_registro.slice(5);
        data.familiar_registro = 'localizado';
      }
      data.profissoes = [...chosen];
      if (aptitudes) data.aptidoes_ids = aptitudes.ids();
      for (const key of Object.keys(data)) if (typeof data[key] === 'string') data[key] = data[key].trim();
      return data;
    }

    function showStep(index, focus = true) {
      aptitudes?.close();
      step = index;
      const minor = isMinor(form.elements.nascimento.value);
      guardian.hidden = !minor;
      if (administrative) {
        form.elements.responsavel.required = minor;
        if (!minor) form.elements.responsavel.value = '';
      }
      if (!administrative) {
        const email = form.elements.email_contato;
        if (!minor) email.value = accountEmail || '';
        else if (!email.value) email.value = accountEmail || '';
        email.readOnly = !minor;
        email.required = true;
      }
      steps.forEach((section, i) => { section.hidden = i !== index; });
      progress.textContent = 'Etapa ' + (index + 1) + ' de ' + steps.length;
      note.textContent = '';
      clearErrors();
      back.hidden = index === 0;
      next.hidden = index === steps.length - 1;
      send.hidden = !next.hidden;
      if (next.hidden) {
        review.replaceChildren();
        const data = values();
        const labels = Object.fromEntries([...form.querySelectorAll('label')].flatMap(label => {
          const input = label.querySelector('input:not([type=checkbox]),select');
          return input ? [[input.name, label.firstChild.textContent]] : [];
        }));
        for (const [name, value] of Object.entries(data)) {
          const displayed = name === 'tipo_documento' && value === 'Cédula' ? identityDocument : value;
          if (value.length && name === 'aptidoes_ids') {
            review.append(element('dt', 'Aptidões e Habilidades'), element('dd', aptitudes.labels().join(', ')));
          } else if (value.length) {
            review.append(element('dt', labels[name] || 'Profissões'), element('dd', Array.isArray(displayed) ? displayed.join(', ') : displayed));
          }
        }
      }
      if (focus) {
        const legend = steps[index].querySelector('legend');
        legend.tabIndex = -1;
        legend.focus();
      }
    }

    function advance() {
      if (valid(step)) showStep(step + 1);
    }

    form.addEventListener('submit', async event => {
      event.preventDefault();
      if (send.disabled) return;
      if (step < steps.length - 1) { advance(); return; }
      // Leva à etapa e ao primeiro campo que impede o envio, sem apagar nada.
      const pending = steps.findIndex((_, i) => !valid(i, false));
      if (pending >= 0) { if (pending !== step) showStep(pending, false); valid(pending); return; }
      const data = values();
      const responsible = administrative ? form.elements.responsavel.value || null : null;
      const fingerprint = JSON.stringify([data, responsible]);
      if (attempt?.fingerprint !== fingerprint) attempt = { fingerprint, uuid: crypto.randomUUID() };
      send.disabled = back.disabled = true;
      note.textContent = 'Enviando…';
      try { await submit(data, responsible, attempt.uuid); }
      catch (error) {
        // Falha de envio, não de campo: próximo passo verdadeiro, sem anunciar envio nem inventar campo inválido.
        note.textContent = (error.message || 'Não foi possível enviar agora.') + ' Seus dados continuam preenchidos; confira a conexão e tente enviar de novo.';
        note.classList.add('gp-falha');
      }
      finally { send.disabled = back.disabled = false; }
    });
    showStep(0, false);
  }

  return { campuses, element, button, wizard, schooling, professionPicker, savedProfessions };
})();
