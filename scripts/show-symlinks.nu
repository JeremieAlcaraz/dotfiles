def short [p: string] {
  $p
  | str replace $"($env.HOME)/c/dotfiles/" "dotfiles:/"
  | str replace $"($env.HOME)/" "~/"
  | str replace -r "^/nix/store/[a-z0-9]{32}-home-manager-files/" "nix:/hm-files/"
  | str replace -r "^/nix/store/[a-z0-9]{32}-" "nix:/"
}

def abs-target [link: string, target: string] {
  if ($target | str starts-with "/") {
    $target
  } else {
    (($link | path dirname) | path join $target | path expand)
  }
}

def resolve-final [start: string] {
  mut current = $start
  mut seen: list<string> = []
  mut hops = 0

  loop {
    if $hops > 12 { break }
    let cur = $current
    let nxt = (do -i { ^readlink $cur } | default "" | str trim)
    if $nxt == "" { break }

    let abs = (abs-target $current $nxt)
    if ($seen | any { |s| $s == $abs }) {
      $current = $abs
      break
    }

    $seen = ($seen | append $abs)
    $current = $abs
    $hops = ($hops + 1)
  }

  $current
}

def main [
  --root(-r): string = "~/.config"  # Root to inspect
  --max-depth(-d): int = 4            # Depth for fd
] {
  let root_abs = ($root | path expand)

  let links = (
    do -i { ^fd --hidden --type symlink --max-depth $max_depth . $root_abs }
    | default ""
    | lines
    | where { |p| $p != "" }
    | each { |p| if ($p | str starts-with "/") { $p } else { $root_abs | path join $p } }
    | sort
  )

  let rows = (
    $links | each { |link|
      let first = (do -i { ^readlink $link } | default "" | str trim)
      let first_abs = if $first == "" { $link } else { abs-target $link $first }
      let final = (resolve-final $link)

      let first_kind = if ($first_abs | str starts-with $"($env.HOME)/c/dotfiles/") {
        "dotfiles"
      } else if ($first_abs | str starts-with "/nix/store/") {
        "nix-store"
      } else {
        "other"
      }

      let final_kind = if ($final | str starts-with $"($env.HOME)/c/dotfiles/") {
        "dotfiles"
      } else if ($final | str starts-with "/nix/store/") {
        "nix-store"
      } else {
        "other"
      }

      let hop = if $first_kind == $final_kind {
        $first_kind
      } else {
        $"($first_kind) → ($final_kind)"
      }

      {
        link: (short $link)
        hop: $hop
        via: (short $first_abs)
        target: (short $final)
      }
    }
  )

  print $"Symlinks under (short $root_abs): (($rows | length))"
  print ""
  if (($rows | length) == 0) {
    print "none"
  } else {
    print ($rows | table -e -w 220)
    print ""
    print "Summary:"
    print (
      $rows
      | group-by hop
      | transpose hop items
      | each { |r| { hop: $r.hop, count: ($r.items | length) } }
      | sort-by hop
      | table -e -w 80
    )
  }
}
