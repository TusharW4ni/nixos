# ql <file>: macOS-style quick look. Space or q closes images/video; q closes PDFs.
case "$(file -Lb --mime-type "$1")" in
  image/*) exec imv -f "$1" ;;
  application/pdf) exec sioyek "$1" ;;
  video/* | audio/*) exec mpv --fs "$1" ;;
  *) exit 0 ;;
esac
