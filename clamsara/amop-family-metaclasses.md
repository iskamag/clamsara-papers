# AMOP family declarations

## The rule

The plist is authoring syntax. The real family declaration is a CLOS class
admitted by a metaclass.

This is the narrow, legitimate use of MOP in Clamsara:

- CLOS/MOP at authoring and cold admission;
- ordinary closed code at target execution;
- no open CLOS dispatch and no allocation in supervisor or collection paths.

Snowgrave closes the authored world. MOP never becomes a runtime dependency of
the collector hot path.

## Shape

An axis choice is a class. A family is a class composed by multiple inheritance:

```lisp
(deffamily g1-family
  structure-regions metadata-side reclamation-trace
  moving-stw-evacuate barriers-satb-pre barriers-card
  scope-global concurrency-concurrent-mark)
```

The mixins are class names. There is no keyword-to-class mapping table, no axis
registry, no family registry, and no builder registry. Family names and axis
choices are ordinary CLOS classes.

## Metaclass responsibilities

`family-class` owns cold definition facts:

- canonical axis choices;
- computed requirements;
- joint-constraint verdict;
- registered builder designator.

It does not own a collector, a scheduler, a pager, a store or runtime state.

Relevant protocol points:

```lisp
(defmethod closer-mop:validate-superclass
    ((class family-class) (super closer-mop:standard-class))
  t)

(defmethod initialize-instance :after ((class family-class) &rest initargs)
  ;; consume :structure, :metadata, ... class options
  ;; canonicalize them into axis-indexed choices
  )

(defmethod closer-mop:finalize-inheritance :after ((class family-class))
  ;; run axis-admits-p, joint constraints, and requirement computation
  ;; reject invalid families at finalization
  )
```

A family instance, if needed, is a cold descriptor whose class carries the
admitted declaration. Runtime collectors are not family instances.

## Generic validation and requirements

`family-declaration-valid-p` and `family-requirements` become generic protocol
operations:

```lisp
(defgeneric family-declaration-valid-p (declaration))
(defgeneric family-requirements (declaration))
```

Their default methods read the family metaclass facts. A family subclass may
add methods for additional admitted combinations. No global hard-coded
predicate grows another case.

## Builders

Builders are generic functions specialized on the family declaration class:

```lisp
(defgeneric build-family (declaration components))

(defmethod build-family ((declaration genimmix-family) components)
  ...)
```

The declaration remains separate from construction logic. A builder assembles
existing components; it does not hide a second collector implementation.

C4 is a valid family class with no admitted builder. The missing builder is an
implementation gate, not a syntax error.

## Components

Component roles are generic protocol roles, not fixed slots on a mega-record.

A component environment provides:

```lisp
(component env role)
(optional-component env role default)
```

Roles are names in an open protocol. The environment may be hash-backed in the
host implementation. The family class never lists every possible role.

## Migration sequence

1. Keep plists as source syntax in `deffamily`.
2. Add `family-class` and custom class options.
3. Make `finalize-inheritance` the admission point.
4. Move `family-declaration-valid-p` and `family-requirements` to generic
   methods over the metaclass facts.
5. Convert built-in families from registry plists to declared classes.
6. Make builders generic and specialized on family classes.
7. Keep `construct-family` as a protocol entry point.

The result is true composition: axes are protocol objects, families are
admitted class declarations, builders are implementations, and components are
roles. Nothing is glued with a machine-sized plist at runtime.
