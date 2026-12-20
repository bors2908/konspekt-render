# konspekt-render

Скрипт для пакетного рендера конспектов через [konspekt-generator](https://github.com/bors2908/konspekt-generator#readme). По умолчанию использует собранный CLI и шрифт из `~/IdeaProjects/konspekt-generator`. Если генератор установлен в другой папке, укажите её через `GENERATOR_DIR`.

Кладите файлы `.md` или `.txt` в `short-notes/`, а рисунки SVG и PNG в `images/`. Соблюдайте относительные пути в Markdown, например `../images/figure.svg`.

```bash
./render-short-notes.sh                                       # PDF в short-notes-pdf/
./render-short-notes.sh --plotter                             # SVG в short-notes-plotter/
./render-short-notes.sh --plotter --plotter-output "./мои SVG" # SVG в указанную папку
```

Чтобы сделать SVG режимом по умолчанию, поставьте `PLOTTER=true` в начале скрипта. Укажите имя файла в конце команды, чтобы отрендерить одну тему. Git игнорирует локальные материалы и результаты в четырёх рабочих папках.
