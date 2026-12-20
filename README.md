# konspekt-render

Скрипт для пакетного рендера конспектов через [konspekt-generator](https://github.com/bors2908/konspekt-generator#readme). Если оба проекта клонированы в одну общую папку, скрипт найдёт собранный CLI и шрифт в соседнем каталоге `../konspekt-generator` относительно своего расположения. Если генератор установлен в другой папке, укажите её через `GENERATOR_DIR`.

Кладите файлы `.md` или `.txt` в `input/`, а рисунки SVG и PNG в `input/images/`. Указывайте пути к рисункам относительно файла Markdown, например `images/figure.svg`.

```bash
./render-short-notes.sh                                       # PDF в output-pdf/
./render-short-notes.sh --plotter                             # SVG в output-plotter/
./render-short-notes.sh --plotter --plotter-output "./мои SVG" # SVG в указанную папку
```

Чтобы сделать SVG режимом по умолчанию, поставьте `PLOTTER=true` в начале скрипта. Укажите имя файла в конце команды, чтобы отрендерить одну тему. Git игнорирует локальные материалы в `input/` и результаты в `output-pdf/` и `output-plotter/`.
