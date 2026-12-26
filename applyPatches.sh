#!/bin/bash
[ -z "$1" ] && echo "please specify patch dir" && exit 2

maindir=$(pwd)
patchesDir=$(realpath "$1") || exit 2
failed=()

while read -r dir; do
  pdir=${dir#"$patchesDir"/}
  cd "$maindir/$pdir" || exit 1
  echo -e "\napplying patches to $pdir\n"

  if [ -d "$(git rev-parse --git-path rebase-apply)" ]; then
    echo "unfinished 'git am' here; finish it or run: git -C $pdir am --abort"
    failed+=("$pdir (unfinished git am)")
    continue
  fi

  for p in "$dir"/*.patch; do
    name=${p##*/}
    subject=$(git mailinfo /dev/null /dev/null < "$p" | sed -n 's/^Subject: //p')

    # skip patches that are already in the tree
    if git apply --reverse --check "$p" 2>/dev/null ||
       { [ -n "$subject" ] && git log -n 300 --format=%s | grep -xF -- "$subject" >/dev/null; }; then
      echo "ALREADY  $name"
    elif git am -3 -q "$p" >/dev/null 2>&1; then
      echo "APPLIED  $name"
    else
      git am --abort >/dev/null 2>&1
      echo "FAILED   $name"
      failed+=("$pdir/$name")
    fi
  done
done < <(find "$patchesDir" -type f -name '*.patch' -printf '%h\n' | sort -u)

cd "$maindir"
if [ ${#failed[@]} -gt 0 ]; then
  echo -e "\n${#failed[@]} problem(s):"
  printf '  %s\n' "${failed[@]}"
  exit 1
fi
echo -e "\nall patches are in place"