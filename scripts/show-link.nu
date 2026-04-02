let src = ($env.HOME | path join "c" "dotfiles")
let config_root = ($env.HOME | path join ".config")

def compact-target [target: string] {
  $target
  | str replace "/nix/store/" ""
  | str replace "-home-manager-files/.config/" "…/"
  | str replace $"($env.HOME)/.config/" ""
  | str replace $"($env.HOME)/c/dotfiles/" ""
}

def find-nearest-symlink [start: string, stop: string] {
  mut current = $start
  mut nearest = ""

  loop {
    let current_path = $current
    let t = (do -i { ^stat -f "%HT" $current_path } | default "" | str trim)
    if $t == "Symbolic Link" {
      $nearest = $current
      break
    }

    if $current == $stop {
      break
    }

    let parent = ($current | path dirname)
    if $parent == $current {
      break
    }

    $current = $parent
  }

  $nearest
}

def main [
  --fast(-f)                 # audit rapide (limité)
  --max-files(-m): int = 80  # nb max de fichiers par dotfile en mode rapide
] {
  let audit = (
    ls $src
    | where type == dir
    | where { |it| (($it.name | path basename) != ".git") }
    | where { |it|
        let name = ($it.name | path basename)
        (($config_root | path join $name) | path exists)
      }
    | each { |pkg|
        let name = ($pkg.name | path basename)
        let pkg_src = ($src | path join $name)
        let pkg_dst = ($config_root | path join $name)
        let pkg_src_xdg = ($pkg_src | path join ".config")
        let has_xdg_layout = ($pkg_src_xdg | path exists)
        let scan_root = if $has_xdg_layout { $pkg_src_xdg } else { $pkg_src }
        let dst_base = $config_root
        let stop_root = if $has_xdg_layout { $config_root } else { $pkg_dst }

        let src_files = if $fast {
          (
            do -i { ^fd --hidden --type file . $scan_root | ^head -n $max_files }
            | default ""
            | lines
            | each { |p| if ($p | str starts-with "/") { $p } else { $scan_root | path join $p } }
            | where { |p| not ($p | str ends-with "/.DS_Store") }
          )
        } else {
          (
            do -i { ^fd --hidden --type file . $scan_root }
            | default ""
            | lines
            | each { |p| if ($p | str starts-with "/") { $p } else { $scan_root | path join $p } }
            | where { |p| not ($p | str ends-with "/.DS_Store") }
          )
        }

        $src_files
        | each { |src_file|
            let rel = ($src_file | str replace $"($scan_root)/" "")
            let dst_file = if $has_xdg_layout {
              ($dst_base | path join $rel)
            } else {
              ($pkg_dst | path join $rel)
            }
            let expected = ($dst_file | str replace $"($config_root)/" "")
            let exists = ($dst_file | path exists)

            if not $exists {
              {
                dotfile: $name
                file: $expected
                status: "missing"
                "via": ""
                "→": ""
              }
            } else {
              let dst_type = (do -i { ^stat -f "%HT" $dst_file } | default "" | str trim)
              let direct_target = if $dst_type == "Symbolic Link" {
                (do -i { ^readlink $dst_file } | default "" | str trim)
              } else {
                ""
              }
              let nearest = (find-nearest-symlink $dst_file $stop_root)
              let nearest_target = if $nearest != "" {
                (do -i { ^readlink $nearest } | default "" | str trim)
              } else {
                ""
              }
              let status = if $dst_type == "Symbolic Link" {
                "symlink"
              } else if $nearest != "" {
                "via-parent-symlink"
              } else {
                "not-linked"
              }
              let via = if $dst_type == "Symbolic Link" {
                $dst_file
              } else if $nearest != "" {
                $nearest
              } else {
                ""
              }
              let target = if $dst_type == "Symbolic Link" { $direct_target } else { $nearest_target }

              {
                dotfile: $name
                file: $expected
                status: $status
                "via": ($via | str replace $"($env.HOME)/" "~/" )
                "→": (compact-target $target)
              }
            }
          }
      }
    | flatten
  )

  let rows = ($audit | sort-by dotfile file)
  let problems = (
    $rows
    | where { |r| ($r.status == "missing") or ($r.status == "not-linked") }
  )
  let parent_links = (
    $rows
    | where status == "via-parent-symlink"
    | group-by dotfile
    | transpose dotfile items
    | each { |r|
        let first = ($r.items | get 0)
        {
          dotfile: $r.dotfile
          files: ($r.items | length)
          via: $first.via
          "→": $first."→"
        }
      }
    | sort-by dotfile
  )

  print $"Mode: (if $fast { 'fast' } else { 'full' })"
  if $fast {
    print $"scan limité à ~($max_files) fichiers par dotfile"
  }

  print ""
  print "Problems (missing / not-linked):"
  if (($problems | length) == 0) {
    print "none"
  } else if $fast {
    print (
      $problems
      | select status dotfile file
      | first 40
      | table -e
    )
    if (($problems | length) > 40) {
      print $"… +(($problems | length) - 40) autres problèmes"
    }
  } else {
    print (
      $problems
      | select status dotfile file via "→"
      | table -e
    )
  }

  print ""
  print "Parent Symlink Mapping:"
  if (($parent_links | length) == 0) {
    print "none"
  } else if $fast {
    print (
      $parent_links
      | select dotfile files
      | table -e
    )
  } else {
    print ($parent_links | table -e)
  }

  print ""
  print "Summary:"
  $rows
  | group-by status
  | transpose status items
  | each { |r| { status: $r.status, count: ($r.items | length) } }
  | sort-by status
  | table -e
}
