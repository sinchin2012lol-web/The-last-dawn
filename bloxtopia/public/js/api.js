async function req(path, options = {}) {
  const opts = { method: options.method || 'GET', credentials: 'same-origin', headers: {} };
  if (options.body !== undefined) {
    opts.headers['Content-Type'] = 'application/json';
    opts.body = JSON.stringify(options.body);
  }
  const res = await fetch(path, opts);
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
  saveAvatar: (avatar) => req('/api/avatar', { method: 'POST', body: { avatar } })
};
