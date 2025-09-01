(function(){
  const $ = (sel)=>document.querySelector(sel);
  const rosterEl = $('#roster');
  const eventSel = $('#eventSelect');

  async function api(path, opts={}){
    const res = await fetch(API_BASE + path, Object.assign({ headers:{'Content-Type':'application/json'} }, opts));
    if(!res.ok){ throw new Error(res.status + ' ' + res.statusText); }
    return res.status === 204 ? null : res.json();
  }

  function renderRoster(items){
    const q = ($('#query').value||'').toLowerCase();
    const list = items.filter(it => it.nome.toLowerCase().includes(q) || it.codigo.toLowerCase().includes(q));
    const rows = list.map(it => `
      <tr>
        <td>${it.nome}</td>
        <td><code>${it.codigo}</code></td>
        <td>${it.presente === 'S' ? '<span class="badge">Presente</span>' : ''}</td>
        <td>
          <button data-cod="${it.codigo}" data-pres="${it.presente==='S'?'N':'S'}" class="toggle button">
            ${it.presente==='S'?'Desmarcar':'Marcar'}
          </button>
        </td>
        <td>${it.checkin_at || ''}</td>
      </tr>`).join('');
    rosterEl.innerHTML = `<div class="table"><table>
      <thead><tr><th>Nome</th><th>Código</th><th>Status</th><th>Ação</th><th>Quando</th></tr></thead>
      <tbody>${rows}</tbody></table></div>`;
    document.querySelectorAll('.toggle').forEach(btn => btn.addEventListener('click', async (e)=>{
      const codigo = e.currentTarget.getAttribute('data-cod');
      const pres = e.currentTarget.getAttribute('data-pres') === 'S';
      await api(`/events/${eventSel.value}/checkin`, {method:'POST', body:JSON.stringify({codigo, presente: pres})});
      await loadRoster();
    }));
  }

  async function loadEvents(){
    const events = await api('/events');
    eventSel.innerHTML = events.items.map(e => `<option value="${e.id}">${e.nome} (${e.dt_inicio})</option>`).join('');
  }

  async function loadRoster(){
    if(!eventSel.value) return;
    const data = await api(`/events/${eventSel.value}/roster`);
    renderRoster(data.items);
  }

  $('#search').addEventListener('click', loadRoster);
  $('#reload').addEventListener('click', loadRoster);
  $('#checkin').addEventListener('click', async ()=>{
    if(!eventSel.value) return;
    const codigo = $('#codigo').value.trim();
    if(!codigo) return;
    await api(`/events/${eventSel.value}/checkin`, {method:'POST', body:JSON.stringify({codigo, presente:true})});
    $('#codigo').value='';
    await loadRoster();
  });

  // init
  loadEvents().then(loadRoster).catch(err => { rosterEl.innerHTML = '<p>Erro ao carregar. Verifique API_BASE e CORS.</p>'; console.error(err); });
})();