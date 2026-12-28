async function req(path, options = {}, attempt = 0) {
  const opts = { method: options.method || 'GET', credentials: 'include', headers: {} };
  if (options.body !== undefined) {
    opts.headers['Content-Type'] = 'application/json';
    opts.body = JSON.stringify(options.body);
  }
  let res;
  try {
    res = await fetch(path, opts);
  } catch {
    // GET повторяем пару раз: сеть могла моргнуть или сервер перезапускался
    if (opts.method === 'GET' && attempt < 2) {
      await new Promise((r) => setTimeout(r, 350 * (attempt + 1)));
      return req(path, options, attempt + 1);
    }
    const err = new Error('Нет связи с сервером. Проверь интернет и обнови страницу.');
    err.network = true;
    throw err;
  }
  let data = {};
  try {
    data = await res.json();
  } catch {
    data = {};
  }
  if (!res.ok) {
    const err = new Error(data.error || `Ошибка ${res.status}`);
    err.status = res.status;
    throw err;
  }
  return data;
}

export const api = {
  me: () => req('/api/me'),
  places: () => req('/api/places'),
  place: (id) => req(`/api/places/${encodeURIComponent(id)}`),
  leaderboard: () => req('/api/leaderboard'),
  profile: (name) => req(`/api/profile/${encodeURIComponent(name)}`),
  signup: (name, password) => req('/api/signup', { method: 'POST', body: { name, password } }),
  login: (name, password) => req('/api/login', { method: 'POST', body: { name, password } }),
  logout: () => req('/api/logout', { method: 'POST' }),
  saveAvatar: (avatar) => req('/api/avatar', { method: 'POST', body: { avatar } }),
  friends: () => req('/api/friends'),
  friendRequest: (name) => req('/api/friends/request', { method: 'POST', body: { name } }),
  friendAccept: (name) => req('/api/friends/accept', { method: 'POST', body: { name } }),
  friendDecline: (name) => req('/api/friends/decline', { method: 'POST', body: { name } }),
  friendRemove: (name) => req('/api/friends/remove', { method: 'POST', body: { name } }),
  myPlaces: () => req('/api/my-places'),
  studioGet: (id) => req(`/api/studio/places/${encodeURIComponent(id)}`),
  studioCreate: (data) => req('/api/studio/places', { method: 'POST', body: data }),
  studioUpdate: (id, data) => req(`/api/studio/places/${encodeURIComponent(id)}`, { method: 'PUT', body: data }),
  studioDelete: (id) => req(`/api/studio/places/${encodeURIComponent(id)}`, { method: 'DELETE' })
};
