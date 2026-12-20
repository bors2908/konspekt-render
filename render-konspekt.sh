#!/usr/bin/env bash
set -eo pipefail

PROJECT_DIR="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")" && pwd)"

# Папки исходников и результатов по умолчанию.
INPUT_DIR="$PROJECT_DIR/input"
OUTPUT_DIR="${OUTPUT_DIR:-$PROJECT_DIR/output-pdf}"
PLOTTER=false # true включает экспорт SVG для плоттера при запуске без флагов.
PLOTTER_OUTPUT_DIR="${PLOTTER_OUTPUT_DIR:-$PROJECT_DIR/output-plotter}"

# По умолчанию генератор находится рядом с этим проектом.
GENERATOR_DIR="${GENERATOR_DIR:-$PROJECT_DIR/../konspekt-generator}"
CLI="$GENERATOR_DIR/dist-node/cli/index.js"
FONT="$GENERATOR_DIR/public/fonts/Pecita.ttf"

# A4 даёт длинным формулам больше места. Для печати тетради на A4 укажите a5.
SHEET=a4
FONT_SIZE=4.2      # Размер почерка в миллиметрах.
CELLS_PER_LINE=2   # Высота строки в клетках.
PARAGRAPH_GAP="${PARAGRAPH_GAP:-}" # Дополнительный интервал в мм. По умолчанию полстроки.
BLOCK_GAP_BEFORE="${BLOCK_GAP_BEFORE:-0}" # Дополнительный отступ в мм перед формулой или рисунком.
BLOCK_GAP_AFTER="${BLOCK_GAP_AFTER:-0}"   # Дополнительный отступ в мм после формулы или рисунка.
PAGE_NUMBERS=false # true включает номера страниц.
DRAW_GRID="${DRAW_GRID:-true}" # false отключает клетку в PDF.
DRAW_RULE="${DRAW_RULE:-true}" # false отключает красную линию в PDF.

# Параметры почерка.
SEED="$(date +%s)" # Для воспроизводимого вывода задайте фиксированное целое число, например 20260830.
BLOTS=true         # false отключает кляксы.
FIXES=true         # false отключает описки и зачёркивания.

# Параметры печати. BOOKLET=true включает раскладку под сшивку.
BOOKLET=false
SIGNATURE=4        # Листов в тетрадке. 0 собирает все листы в одну пачку.
BINDING=left       # Сторона сшивки, left или right.
FLIP_BACKS=false   # true разворачивает обороты на 180°.

plotter_output_specified=false
names=()
while (($#)); do
  case "$1" in
    --plotter)
      PLOTTER=true
      shift
      ;;
    --plotter-output)
      if [[ -z "${2:-}" || "$2" == -* ]]; then
        printf 'Укажите папку после --plotter-output.\n' >&2
        exit 1
      fi
      PLOTTER_OUTPUT_DIR="$2"
      plotter_output_specified=true
      shift 2
      ;;
    -h|--help)
      cat <<'EOF'
Использование: ./render-konspekt.sh [--plotter] [--plotter-output ПАПКА] [--] [ИМЯ_ФАЙЛА ...]

Без имён файлов рендерит все .md и .txt из input.
Формат по умолчанию задаёт PLOTTER в начале скрипта. При PLOTTER=false сохраняет PDF в output-pdf.
--plotter         Сохраняет страницы SVG в отдельной подпапке для каждой темы.
--plotter-output  Папка для результатов плоттера (по умолчанию output-plotter).
EOF
      exit 0
      ;;
    --)
      shift
      names+=("$@")
      break
      ;;
    -*)
      printf 'Неизвестный параметр: %s. См. --help.\n' "$1" >&2
      exit 1
      ;;
    *)
      names+=("$1")
      shift
      ;;
  esac
done

if [[ "$plotter_output_specified" == true && "$PLOTTER" != true ]]; then
  printf 'Для --plotter-output включите режим плоттера через PLOTTER=true или --plotter.\n' >&2
  exit 1
fi

if [[ ! -f "$CLI" || ! -f "$FONT" ]]; then
  printf 'Нет CLI или шрифта в %s. Соберите их командами pnpm install, pnpm build:node и pnpm fonts.\n' \
    "$GENERATOR_DIR" >&2
  exit 1
fi

shopt -s nullglob nocaseglob nocasematch
# Без имён файлов рендерим все темы.
if ((${#names[@]})); then
  sources=()
  for name in "${names[@]}"; do
    if [[ "$name" == */* || ! -f "$INPUT_DIR/$name" ]] ||
      [[ "$name" != *.md && "$name" != *.txt ]]; then
      printf 'Укажите имя файла .md или .txt из %s: %s\n' "$INPUT_DIR" "$name" >&2
      exit 1
    fi
    sources+=("$INPUT_DIR/$name")
  done
else
  sources=("$INPUT_DIR"/*.md "$INPUT_DIR"/*.txt)
fi
if ((${#sources[@]} == 0)); then
  printf 'Нет файлов .md или .txt в %s\n' "$INPUT_DIR" >&2
  exit 1
fi

options=(--font "$FONT" --sheet "$SHEET" --size "$FONT_SIZE"
  --cells-per-line "$CELLS_PER_LINE" --seed "$SEED")
[[ "$PAGE_NUMBERS" == true ]] && options+=(--page-numbers)
[[ "$DRAW_GRID" == false ]] && options+=(--no-grid)
[[ "$DRAW_RULE" == false ]] && options+=(--no-rule)
[[ "$BLOTS" == false ]] && options+=(--no-blots)
[[ "$FIXES" == false ]] && options+=(--no-fixes)
if [[ "$PLOTTER" == true ]]; then
  options+=(--plotter)
  output_dir="$PLOTTER_OUTPUT_DIR"
  output_suffix=""
  output_label="комплектов SVG"
else
  output_dir="$OUTPUT_DIR"
  output_suffix=".pdf"
  output_label="PDF"
fi
if [[ "$PLOTTER" != true && "$BOOKLET" == true ]]; then
  options+=(--booklet --signature "$SIGNATURE" --binding "$BINDING")
  [[ "$FLIP_BACKS" == true ]] && options+=(--flip-backs)
fi

mkdir -p -- "$output_dir"
output_dir="$(cd -- "$output_dir" && pwd)"
staging_dir="$(mktemp -d "$output_dir/.render.XXXXXXXX")"
trap 'rm -rf -- "$staging_dir"' EXIT

outputs=()
for source in "${sources[@]}"; do
  name="${source##*/}"
  output_name="${name%.*}$output_suffix"
  if [[ -e "$staging_dir/$output_name" ]]; then
    printf 'Несколько исходников дают один результат: %s\n' "$output_name" >&2
    exit 1
  fi

  render_options=("${options[@]}")
  if [[ "$name" == *.md ]]; then
    render_options+=(--handwritten-images --handwritten-latex
      --block-gap-before "$BLOCK_GAP_BEFORE" --block-gap-after "$BLOCK_GAP_AFTER")
    [[ -z "$PARAGRAPH_GAP" ]] || render_options+=(--paragraph-gap "$PARAGRAPH_GAP")
  fi
  node "$CLI" "${render_options[@]}" --output "$staging_dir/$output_name" "$source" >/dev/null
  outputs+=("$output_name")
  printf 'Готово: %s\n' "$output_name"
done

publish_plotter_pages() {
  local staged="$1" destination="$2" page filename
  local -a stale_pages=()
  mkdir -p -- "$destination"
  for page in "$staged"/page-*.svg; do
    filename="${page##*/}"
    if [[ -d "$destination/$filename" ]]; then
      printf 'Путь страницы занят папкой: %s\n' "$destination/$filename" >&2
      return 1
    fi
  done
  # При повторном рендере удаляем лишние старые страницы этой темы.
  for page in "$destination"/page-*.svg; do
    filename="${page##*/}"
    if [[ -f "$page" && "$filename" =~ ^page-[0-9]{3,}\.svg$ && ! -f "$staged/$filename" ]]; then
      stale_pages+=("$page")
    fi
  done
  mv -f -- "$staged"/page-*.svg "$destination/"
  if ((${#stale_pages[@]})); then
    rm -- "${stale_pages[@]}"
  fi
}

for output_name in "${outputs[@]}"; do
  if [[ "$PLOTTER" == true ]]; then
    publish_plotter_pages "$staging_dir/$output_name" "$output_dir/$output_name"
  else
    mv -f -- "$staging_dir/$output_name" "$output_dir/"
  fi
done
printf 'Сохранено %s: %s. Папка: %s\n' "$output_label" "${#outputs[@]}" "$output_dir"
