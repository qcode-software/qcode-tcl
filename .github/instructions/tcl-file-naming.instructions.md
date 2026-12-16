---
applyTo: "**/*.tcl"
---
<!-- Synced centrally; do not edit here. Local changes are overwritten by the next sync. -->

# File naming in Tcl repositories

## Scope

Apply when adding or renaming Tcl source *.tcl files.

## Tcl source files

- Name a source file for the procedure or group of related procedures it contains.
- Prefer `snake_case` filenames.
- Under the Tcl source directory, choose the directory to match the procedure namespace and the
  filename stem to match the start of the unqualified procedure name.
- For example, the file `tcl/orders/dispatch.tcl` can define the proc `orders::dispatch_send`
- For example, the file `tcl/orders_dispatch.tcl` can define the proc `orders_dispatch_send`
