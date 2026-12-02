'use strict';

window.genesisTotp = function (auth) {
  const dialog = document.createElement('dialog');
  dialog.className = 'gn-totp';
  dialog.setAttribute('aria-labelledby', 'gn-totp-title');
  const title = document.createElement('h2');
  title.id = 'gn-totp-title';
  title.textContent = 'Confirmação de segurança';
  const form = document.createElement('form');
  const instruction = document.createElement('p');
  const secret = document.createElement('code');
  const label = document.createElement('label');
  label.textContent = 'Código de seis dígitos';
  const input = document.createElement('input');
  input.inputMode = 'numeric';
  input.autocomplete = 'one-time-code';
  input.pattern = '[0-9]{6}';
  input.maxLength = 6;
  input.required = true;
  label.append(input);
  const factor = document.createElement('select');
  factor.setAttribute('aria-label', 'Autenticador');
  const message = document.createElement('p');
  message.setAttribute('role', 'status');
  const submit = document.createElement('button');
  submit.textContent = 'Confirmar';
  const cancel = document.createElement('button');
  cancel.type = 'button';
  cancel.className = 'secondary';
  cancel.textContent = 'Cancelar';
  form.append(instruction, secret, factor, label, message, submit, cancel);
  dialog.append(title, form);
  document.body.append(dialog);

  let active;
  let enrollment;
  cancel.onclick = () => dialog.close();
  dialog.addEventListener('close', () => {
    if (dialog.open) return;
    const pending = active;
    active = undefined;
    pending?.resolve(false);
    secret.textContent = '';
    input.value = '';
  });

  form.onsubmit = async event => {
    event.preventDefault();
    if (!active || submit.disabled) return;
    const pending = active;
    submit.disabled = true;
    cancel.disabled = true;
    message.textContent = '';
    try {
      const { error } = await auth.mfa.challengeAndVerify({factorId: factor.value, code: input.value});
      if (error) throw error;
      enrollment = undefined;
      if (active === pending && dialog.open) {
        active = undefined;
        secret.textContent = '';
        input.value = '';
        dialog.close();
        pending.resolve(true);
      }
    } catch {
      if (active === pending && dialog.open) {
        message.textContent = 'O código não foi confirmado. Confira o aplicativo e tente novamente.';
        input.select();
      }
    } finally {
      submit.disabled = false;
      cancel.disabled = false;
    }
  };

  async function configure(pending) {
    try {
      const { data, error } = await auth.mfa.listFactors();
      if (error) throw error;
      if (active !== pending || !dialog.open) return;
      const verified = data.totp.filter(item => item.status === 'verified');
      if (!verified.length) {
        if (!enrollment) {
          const result = await auth.mfa.enroll({ factorType: 'totp' });
          if (result.error) throw result.error;
          enrollment = result.data;
        }
        if (active !== pending || !dialog.open) return;
        instruction.textContent = 'Adicione esta chave a um aplicativo autenticador e digite o código gerado.';
        secret.textContent = enrollment.totp.secret;
        factor.add(new Option('Novo autenticador', enrollment.id));
      } else {
        instruction.textContent = 'Digite o código do seu aplicativo autenticador.';
        for (const [index, item] of verified.entries()) {
          factor.add(new Option(item.friendly_name || 'Autenticador ' + (index + 1), item.id));
        }
      }
      factor.hidden = factor.options.length === 1;
      label.hidden = false;
      submit.disabled = false;
      input.focus();
    } catch {
      if (active === pending && dialog.open) {
        message.textContent = 'Não foi possível preparar o autenticador. Feche esta janela e tente novamente.';
      }
    }
  }

  return {
    confirm() {
      if (active) return active.promise;
      let resolve;
      const promise = new Promise(done => { resolve = done; });
      const pending = { promise, resolve };
      active = pending;
      factor.replaceChildren();
      factor.hidden = true;
      label.hidden = true;
      submit.disabled = true;
      input.value = '';
      message.textContent = '';
      instruction.textContent = 'Consultando autenticadores…';
      dialog.showModal();
      void configure(pending);
      return promise;
    },
    destroy() {
      if (dialog.open) dialog.close();
      active?.resolve(false);
      active = undefined;
      enrollment = undefined;
      dialog.remove();
    }
  };
};
