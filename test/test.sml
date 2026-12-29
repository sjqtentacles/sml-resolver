structure Tests =
struct
  open Harness
  structure R = Resolver

  fun v s = R.parseVersion s
  fun find pkg asn =
      case List.find (fn (p, _) => p = pkg) asn of SOME (_, ver) => SOME ver | NONE => NONE

  fun run () =
  let
    val () = section "simple resolve"
    val bVers = [v "1.0.0", v "1.2.0", v "2.0.0"]
    val specs =
      [ { name = "A", versions = [v "1.0.0"], requires = [("B", R.parseRange "^1.0.0")] }
      , { name = "B", versions = bVers, requires = [] }
      ]
    val asn = R.resolve specs
    val () = check "resolves A" (find "A" asn = SOME (v "1.0.0"))
    val () = check "picks B 1.2.0" (find "B" asn = SOME (v "1.2.0"))

    val () = section "conflict"
    val conflictSpecs =
      [ { name = "A", versions = [v "1.0.0"], requires = [("B", R.parseRange "^2.0.0")] }
      , { name = "C", versions = [v "1.0.0"], requires = [("B", R.parseRange "^1.0.0")] }
      , { name = "B", versions = bVers, requires = [] }
      ]
    val () = check "conflict is NONE" (R.resolveSafe conflictSpecs = NONE)
    val () = checkRaises "conflict raises" (fn () => ignore (R.resolve conflictSpecs))

    val () = section "diamond"
    val dSpecs =
      [ { name = "A", versions = [v "1.0.0"], requires = [("B", R.parseRange ">=1.0.0"), ("C", R.parseRange ">=1.0.0")] }
      , { name = "B", versions = [v "1.0.0"], requires = [("D", R.parseRange "^1.0.0")] }
      , { name = "C", versions = [v "1.0.0"], requires = [("D", R.parseRange "^2.0.0")] }
      , { name = "D", versions = [v "1.0.0", v "2.0.0"], requires = [] }
      ]
    val () = check "diamond unsat" (R.resolveSafe dSpecs = NONE)

    val () = section "every incoming range is honoured"
    fun spec name vers reqs =
      { name = name, versions = List.map v vers
      , requires = List.map (fn (p, r) => (p, R.parseRange r)) reqs }
    fun show specs =
      String.concatWith ", "
        (List.map (fn (p, ver) => p ^ "@" ^ R.versionString ver) (R.resolve specs))
      handle R.Conflict msg => "Conflict: " ^ msg
    val cVers = ["1.0.0", "1.5.0", "2.0.0", "3.0.0"]
    fun two (r1, r2) =
      [ spec "A" ["1.0.0"] [("C", r1)], spec "B" ["1.0.0"] [("C", r2)], spec "C" cVers [] ]
    val () = checkString "highest version inside both ranges"
               ("B@1.0.0, C@1.5.0, A@1.0.0", show (two (">=1.0.0", "<2.0.0")))
    val () = checkString "same answer with the ranges swapped"
               ("B@1.0.0, C@1.5.0, A@1.0.0", show (two ("<2.0.0", ">=1.0.0")))
    val () = checkString "single version in the intersection"
               ("B@1.0.0, C@2.0.0, A@1.0.0", show (two (">=2.0.0", "<=2.0.0")))

    val () = section "requirement with no candidate version"
    val () = checkString "second requirer does not mask it"
               ("Conflict: unsatisfiable constraints",
                show [ spec "A" ["1.0.0"] [("B", "^3.0.0")]
                     , spec "C" ["1.0.0"] [("B", "^1.0.0")]
                     , spec "B" ["1.0.0", "2.0.0"] [] ])
    val () = checkString "single requirer"
               ("Conflict: unsatisfiable constraints",
                show [ spec "A" ["1.0.0"] [("B", "^3.0.0")], spec "B" ["1.0.0"] [] ])

    val () = section "package nothing depends on gets its highest version"
    val () = checkString "ascending list" ("A@2.0.0", show [spec "A" ["1.0.0", "2.0.0"] []])
    val () = checkString "descending list" ("A@2.0.0", show [spec "A" ["2.0.0", "1.0.0"] []])

    val () = section "duplicate versions and packages"
    val () = checkString "version listed twice"
               ("B@1.0.0", show [spec "B" ["1.0.0", "v1.0.0"] []])
    val () = checkString "duplicate among others, as a dependency"
               ("B@1.1.0, A@1.0.0",
                show [ spec "A" ["1.0.0"] [("B", "^1.0.0")]
                     , spec "B" ["1.1.0", "1.0.0", "1.1.0", "2.0.0"] [] ])
    val () = checkString "package listed twice"
               ("Conflict: duplicate package A",
                show [spec "A" ["1.0.0"] [], spec "A" ["0.5.0"] []])
    val () = check "and NONE from resolveSafe"
               (R.resolveSafe [spec "A" ["1.0.0"] [], spec "A" ["1.0.0", "2.0.0"] []] = NONE)
    val () = checkString "package listed twice with the same versions"
               ("A@1.0.0", show [spec "A" ["1.0.0"] [], spec "A" ["1.0.0"] []])
    val () = checkString "requirements of both specs count"
               ("C@1.5.0, A@2.0.0",
                show [ spec "A" ["1.0.0", "2.0.0"] [("C", ">=1.0.0")]
                     , spec "A" ["2.0.0", "1.0.0"] [("C", "<2.0.0")]
                     , spec "C" cVers [] ])

    val () = section "range edges follow node-semver"
    val () = checkString "<* matches nothing"
               ("Conflict: unsatisfiable constraints",
                show [ spec "A" ["1.0.0"] [("B", "<*")], spec "B" ["1.0.0"] [] ])
    val () = checkString "space after an operator"
               ("B@2.0.0, A@1.0.0",
                show [ spec "A" ["1.0.0"] [("B", ">= 1.0.0")]
                     , spec "B" ["1.0.0", "2.0.0"] [] ])

    val () = section "semver helpers"
    val () = checkString "version round-trip" ("1.2.3", R.versionString (v "1.2.3"))
  in
    Harness.run ()
  end
end
