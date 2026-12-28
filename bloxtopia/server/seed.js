/**
 * Демо-времена для таблиц рекордов.
 *
 * Это не аккаунты: у них нет профиля, входа и статистики, только имя и время,
 * чтобы таблица на странице мира не была пустой на свежей установке.
 * Побить их можно обычным забегом — твой результат встанет выше.
 */

export const DEMO_TIMES = {
  'obby-tower': [
    ['BloxBuilder', 41_800],
    ['NeonFox', 48_300],
    ['Kotik_2013', 55_100],
    ['SkyJump', 62_700],
    ['MegaNoob', 78_400],
  ],
  'lava-escape': [
    ['LavaKing', 52_600],
    ['BloxBuilder', 58_900],
    ['Kotik_2013', 66_200],
    ['NeonFox', 73_500],
    ['MegaNoob', 88_100],
  ],
  'neon-rush': [
    ['NeonFox', 44_200],
    ['SpeedCat', 49_700],
    ['BloxBuilder', 57_800],
    ['SkyJump', 65_300],
    ['MegaNoob', 71_900],
  ],
  'candy-climb': [
    ['SweetTooth', 39_500],
    ['Kotik_2013', 46_100],
    ['NeonFox', 52_400],
    ['SkyJump', 61_800],
    ['MegaNoob', 70_200],
  ],
  'sky-islands': [
    ['SkyJump', 57_300],
    ['BloxBuilder', 63_800],
    ['SpeedCat', 71_200],
    ['NeonFox', 79_600],
    ['MegaNoob', 92_400],
  ],
  'frost-peaks': [
    ['IceWolf', 61_700],
    ['BloxBuilder', 68_200],
    ['SkyJump', 75_900],
    ['Kotik_2013', 84_300],
    ['MegaNoob', 97_100],
  ],
  'sunset-parkour': [
    ['SpeedCat', 48_800],
    ['NeonFox', 54_600],
    ['SkyJump', 62_100],
    ['BloxBuilder', 70_700],
    ['MegaNoob', 82_300],
  ],
  'classic-baseplate': [
    ['BloxBuilder', 35_900],
    ['Kotik_2013', 42_400],
    ['NeonFox', 49_800],
    ['SpeedCat', 58_200],
    ['MegaNoob', 66_500],
  ],
};

export function demoBest(placeId) {
  return (DEMO_TIMES[placeId] || []).map(([name, ms]) => ({ name, ms, demo: true }));
}
