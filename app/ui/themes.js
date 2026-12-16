const THEMES = {
  'Quomi':            { Dark: true,  Bg: '#0D0F12', Card: '#17161B', Line: '#2A2730', Track: '#26232C', Text: '#F4F2F5', Muted: '#8F8996', Brand: '#FF6A00', Low: '#D9F08C', Mid: '#FF9F43', High: '#FF5A5F', Green: '#3DD68C', Yellow: '#FFC53D', Red: '#FF6369' },
  'Dracula':          { Dark: true,  Bg: '#282A36', Card: '#21222C', Line: '#44475A', Track: '#44475A', Text: '#F8F8F2', Muted: '#9AA2D0', Brand: '#FF79C6', Low: '#50FA7B', Mid: '#FFB86C', High: '#FF5555', Green: '#50FA7B', Yellow: '#F1FA8C', Red: '#FF5555' },
  'Nord':             { Dark: true,  Bg: '#2E3440', Card: '#3B4252', Line: '#4C566A', Track: '#434C5E', Text: '#ECEFF4', Muted: '#A3ACBD', Brand: '#88C0D0', Low: '#A3BE8C', Mid: '#EBCB8B', High: '#BF616A', Green: '#A3BE8C', Yellow: '#EBCB8B', Red: '#BF616A' },
  'One Dark':         { Dark: true,  Bg: '#282C34', Card: '#21252B', Line: '#3E4451', Track: '#3E4451', Text: '#DCDFE4', Muted: '#8B929E', Brand: '#61AFEF', Low: '#98C379', Mid: '#E5C07B', High: '#E06C75', Green: '#98C379', Yellow: '#E5C07B', Red: '#E06C75' },
  'Solarized Light':  { Dark: false, Bg: '#FDF6E3', Card: '#EEE8D5', Line: '#DDD6C1', Track: '#E6DFCA', Text: '#073642', Muted: '#657B83', Brand: '#268BD2', Low: '#859900', Mid: '#B58900', High: '#DC322F', Green: '#859900', Yellow: '#B58900', Red: '#DC322F' },
  'GitHub Light':     { Dark: false, Bg: '#FFFFFF', Card: '#F6F8FA', Line: '#D0D7DE', Track: '#EAEEF2', Text: '#1F2328', Muted: '#59636E', Brand: '#0969DA', Low: '#1A7F37', Mid: '#9A6700', High: '#CF222E', Green: '#1A7F37', Yellow: '#9A6700', Red: '#CF222E' },
  'Catppuccin Latte': { Dark: false, Bg: '#EFF1F5', Card: '#E6E9EF', Line: '#CCD0DA', Track: '#DCE0E8', Text: '#4C4F69', Muted: '#6C6F85', Brand: '#8839EF', Low: '#40A02B', Mid: '#DF8E1D', High: '#D20F39', Green: '#40A02B', Yellow: '#DF8E1D', Red: '#D20F39' },
};
const OPTIONS = {
  levels: [0, 25, 50, 75, 90],
  scales: { 'Pequeno': 1.0, 'Médio': 1.3, 'Grande': 1.6, 'Enorme': 2.0 },
  intervals: [5, 10, 15, 30, 60],
  minInterval: 5,
};
const invoke = (command, args = {}) => window.__TAURI__.core.invoke(command, args);
const listen = (event, handler) => window.__TAURI__.event.listen(event, handler);
const alpha = (hex, transparency) => hex + Math.round(255 * (1 - transparency / 100)).toString(16).padStart(2, '0');
