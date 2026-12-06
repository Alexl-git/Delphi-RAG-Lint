unit DLT.T3s4.RenameOtherPaths;

/// <summary>Twin of run_rename_other_paths.ps1 (PARTIAL, 12 of its 17 checks). E-RENAME-OTHER-PATHS: `lint --fix` naming renames go through the proof `rename --apply` uses (RenameProof), not the bare edit sets. Unsound renames that COMPILE or leave a token nobody mentions are refused by name ([no-ref-occurrence] for a read inside an inactive {$IFDEF}, [capture-local] for a param renamed onto a global the routine reads); the controls (Height -> FHeight, yv -> pYv, doIt -> DoIt over an inactive-branch token) are renamed in the same runs; a unit two projects own is dropped in EVERY project while one project's inactive branch holds the token, and lands in both once that branch is clean.</summary>
/// <remarks>NOT twinned (5 checks, LSP over stdin): L1 .. L4 and L6, the `lsp` server's textDocument/rename answers (refused / proved edits / library refusal / case-only / nothing written); TDLProcess cannot feed stdin. Every --apply says --no-compile-gate, as the runner does. The runner's engine COPY with its own drag-lint.json becomes the hermetic engine plus DRAGLINT_MANIFEST naming the lab's manifest (no file written beside the exe). Spawned engine. Category t3s4.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T2c4.Common;

type
  /// <summary>run_rename_other_paths.ps1 twin.</summary>
  [TestFixture]
  [Category('t3s4')]
  TDLT3s4RenameOtherPathsTest = class
  strict private
    FRec: TC4Rec;
  public
    /// <summary>Runs the whole script once.</summary>
    [SetupFixture] procedure SetupFixture;
    /// <summary>Frees the recorder.</summary>
    [TearDownFixture] procedure TearDownFixture;
    /// <summary>One test per Check of the runner.</summary>
    /// <param name="pId">Check id.</param>
    [Test]
    [TestCaseProvider('DLTC4Checks')]
    procedure T1RenameOtherPathsCheck(const pId: string);
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  Winapi.Windows,
  DLT.Process,
  DLT.T3s4.Common;

const
  MANIFEST_ENV = 'DRAGLINT_MANIFEST';

type
  /// <summary>The run state: the fixture, the library DB and the manifest in effect.</summary>
  TOp = record
    Fx: TC4Fx;
    Lib: string;
  end;

function ShapeText: string;
begin
  Result:= TT3s4.Lines(['unit uShape;', '', 'interface', '', 'type', '  TShape = class', '  private', '    Width: Integer;', '    Height: Integer;', '  public',
    '    function GetW: Integer;', '    function GetH: Integer;', '    procedure doIt;', '  end;', '', 'var', '  pXv: Integer;', '',
    'function UseCapture(xv: Integer): Integer;', 'function UseClean(yv: Integer): Integer;', '', 'implementation', '',
    'function TShape.GetW: Integer;', 'begin', '  {$IFDEF NEVER_DEFINED}', '  Result:= Width + 1;', '  {$ELSE}', '  Result:= Width;', '  {$ENDIF}', 'end;', '',
    'function TShape.GetH: Integer;', 'begin', '  Result:= Height;', 'end;', '',
    'procedure TShape.doIt;', 'begin', '  {$IFDEF NEVER_DEFINED}', '  doIt;', '  {$ENDIF}', 'end;', '',
    'function UseCapture(xv: Integer): Integer;', 'begin', '  Result:= xv + pXv;', 'end;', '',
    'function UseClean(yv: Integer): Integer;', 'begin', '  Result:= yv;', 'end;', '', 'end.']);
end;

function Jp(const pPath: string): string;
begin
  Result:= pPath.Replace('\', '\\');
end;

/// <summary>The runner's New-Lab: project S around uShape.pas, the two-project shared unit, the manifest (via DRAGLINT_MANIFEST) and the indexes.</summary>
function NewLab(const pOp: TOp; const pName: string): string;
begin
  var Root: string:= pOp.Fx.P(pName);
  TT3s4.PutAscii(Root + '\S\uShape.pas', ShapeText);
  TT3s4.PutAscii(Root + '\S\S.dpr', TT3s4.Lines(['program S;', '', 'uses', '  uShape in ''uShape.pas'';', '', 'begin', 'end.']));
  TT3s4.PutAscii(Root + '\shared\uShared.pas', TT3s4.Lines(['unit uShared;', '', 'interface', '', 'const', '  My_Const = 1;', '', 'implementation', '', 'end.']));
  TT3s4.PutAscii(Root + '\A\uA.pas', TT3s4.Lines(['unit uA;', '', 'interface', '', 'uses', '  uShared;', '', 'function Get: Integer;', '', 'implementation', '', 'function Get: Integer;', 'begin',
    '  Result:= My_Const;', 'end;', '', 'end.']));
  TT3s4.PutAscii(Root + '\B\uB.pas', TT3s4.Lines(['unit uB;', '', 'interface', '', 'uses', '  uShared;', '', 'function Get: Integer;', '', 'implementation', '', 'function Get: Integer;', 'begin',
    '  {$IFDEF NEVER_DEFINED}', '  Result:= My_Const + 1;', '  {$ELSE}', '  Result:= My_Const;', '  {$ENDIF}', 'end;', '', 'end.']));
  for var P: string in ['A', 'B'] do
    TT3s4.PutAscii(Root + '\' + P + '\' + P + '.dpr', TT3s4.Lines(['program ' + P + ';', '', 'uses', '  uShared in ''..\shared\uShared.pas'',', '  u' + P + ' in ''u' + P + '.pas'';', '', 'begin', 'end.']));
  TT3s4.PutAscii(Root + '\manifest.json', TT3s4.Lines(['{ "indexes": { "sections": [',
    '  { "name": "S", "include": ["' + Jp(Root) + '\\S\\S.dpr"], "db": "' + Jp(Root) + '\\S.sqlite" },',  // dl:ok hardcoded-absolute-path@90bb -- REVIEWED 2026-12-05 DTEST3: fixture manifest JSON text naming the scratch lab folder; inert text the engine reads back, no machine path is probed
    '  { "name": "A", "include": ["' + Jp(Root) + '\\A\\A.dpr"], "db": "' + Jp(Root) + '\\A.sqlite" },',  // dl:ok hardcoded-absolute-path@f548 -- REVIEWED 2026-12-05 DTEST3: fixture manifest JSON text naming the scratch lab folder; inert text the engine reads back, no machine path is probed
    '  { "name": "B", "include": ["' + Jp(Root) + '\\B\\B.dpr"], "db": "' + Jp(Root) + '\\B.sqlite" }', ']}}']));  // dl:ok hardcoded-absolute-path@ebe7 -- REVIEWED 2026-12-05 DTEST3: fixture manifest JSON text naming the scratch lab folder; inert text the engine reads back, no machine path is probed
  TT3s4.PutAscii(Root + '\cfg.json', TT3s4.Lines(['{ "naming": { "field_prefix": "F", "param_prefix": "p", "const_case": ["PascalCase"] } }']));
  SetEnvironmentVariable(MANIFEST_ENV, PChar(Root + '\manifest.json'));
  for var P: string in ['S', 'A', 'B'] do
    TT3s4.Eng(pOp.Fx, ['index', '--project', Root + '\' + P + '\' + P + '.dpr', '--db', Root + '\' + P + '.sqlite', '--library-db', 'none']);
  Result:= Root;
end;

/// <summary>The runner's Run for a lab: one `lint-all` / `lint` verb with the lab's config and the explicit library, no compile gate.</summary>
function Fix(const pOp: TOp; const pVerb: array of string; const pRoot, pDbName, pRule: string; const pTail: array of string): TDLProcResult;
begin
  var A: TArray<string>:= [];
  for var S: string in pVerb do
    A:= A + [S];
  A:= A + ['--db', pRoot + '\' + pDbName + '.sqlite', '--config', pRoot + '\cfg.json', '--library-db', pOp.Lib];
  if pRule <> '' then
    A:= A + ['--rule', pRule];
  for var S: string in pTail do
    A:= A + [S];
  Result:= TT3s4.Eng(pOp.Fx, A);
end;

/// <summary>The runner's lint-all --rule R --fix --apply --no-compile-gate --quiet over a lab's S project.</summary>
function LintAllFix(const pOp: TOp; const pRoot, pRule: string): TDLProcResult;
begin
  Result:= Fix(pOp, ['lint-all'], pRoot, 'S', pRule, ['--fix', '--apply', '--no-compile-gate', '--quiet']);
end;
procedure TDLT3s4RenameOtherPathsTest.SetupFixture;
begin
  FRec:= TC4Rec.Create;
  var Fx: TC4Fx:= TC4Fx.Create('t3s4otherpaths');
  try
    var Op: TOp;
    Op.Fx:= Fx;
    Op.Lib:= TT3s4.MakeLib(Fx);
    var R0: string:= NewLab(Op, 'lsp');
    var Q: TDLProcResult:= TT3s4.Eng(Fx, ['query', '--name', 'Width', '--db', R0 + '\S.sqlite']);
    FRec.Add('F1 fixture indexed', C4Rx(Q.Both, 'Width'), Q.Both);

    var R1: string:= NewLab(Op, 'fieldfix');
    var O: TDLProcResult:= LintAllFix(Op, R1, 'field-name-prefix');
    var T: string:= TT3s4.Txt(R1 + '\S\uShape.pas');
    FRec.Add('N1 Width is left whole: the declaration and both reads keep the old name',
      (C4Cnt(T, '    Width: Integer;') > 0) and (C4Cnt(T, 'Result:= Width \+ 1;') > 0) and (C4Cnt(T, 'Result:= Width;') > 0), T);
    FRec.Add('N2 the run names why: skipped (not-proved), [no-ref-occurrence]', C4Rx(O.Both, 'not-proved') and C4Rx(O.Both, 'no-ref-occurrence'), O.Both);
    FRec.Add('N3 control: Height -> FHeight everywhere in the same run', (C4Cnt(T, '    FHeight: Integer;') > 0) and (C4Cnt(T, 'Result:= FHeight;') > 0) and (C4Cnt(T, '\bHeight\b') = 0), T);

    var R2: string:= NewLab(Op, 'paramfix');
    O:= LintAllFix(Op, R2, 'param-name-prefix');
    T:= TT3s4.Txt(R2 + '\S\uShape.pas');
    FRec.Add('N4 xv -> pXv is refused: the routine reads the global pXv, and it would compile', (C4Cnt(T, 'Result:= xv \+ pXv;') > 0) and (C4Cnt(T, 'UseCapture\(xv: Integer\)') > 0), T);
    FRec.Add('N5 the run names [capture-local]', C4Rx(O.Both, 'capture-local'), O.Both);
    FRec.Add('N6 control: yv -> pYv in header, body and interface', (C4Cnt(T, 'Result:= pYv;') > 0) and (C4Cnt(T, 'UseClean\(pYv: Integer\)') = 2), T);

    var R3: string:= NewLab(Op, 'casefix');
    O:= LintAllFix(Op, R3, 'method-pascalcase');
    T:= TT3s4.Txt(R3 + '\S\uShape.pas');
    FRec.Add('N7 doIt -> DoIt is written over the inactive-branch token: case only, nothing to prove', (C4Cnt(T, 'procedure DoIt;') > 0) and (C4Cnt(T, 'procedure TShape\.DoIt;') > 0), O.Both);

    var R4: string:= NewLab(Op, 'fixline');
    var H: string:= TT3s4.Txt(R4 + '\S\uShape.pas');
    O:= Fix(Op, ['lint', '--file', R4 + '\S\uShape.pas'], R4, 'S', '', ['--fix', '--fix-line', '8', '--fix-rule', 'field-name-prefix', '--apply', '--no-compile-gate']);
    FRec.Add('N8 --fix-line (the IDE''s single fix): refused with the reason, nothing written', C4Rx(O.Both, 'autofix: rename refused') and C4Rx(O.Both, 'no-ref-occurrence') and (TT3s4.Txt(R4 + '\S\uShape.pas') = H), O.Both);

    var R5: string:= NewLab(Op, 'owners');
    var Hs: string:= TT3s4.Txt(R5 + '\shared\uShared.pas') + TT3s4.Txt(R5 + '\A\uA.pas') + TT3s4.Txt(R5 + '\B\uB.pas');
    O:= Fix(Op, ['lint', '--file', R5 + '\shared\uShared.pas'], R5, 'A', 'const-casing', ['--fix', '--apply', '--no-compile-gate']);
    var Now: string:= TT3s4.Txt(R5 + '\shared\uShared.pas') + TT3s4.Txt(R5 + '\A\uA.pas') + TT3s4.Txt(R5 + '\B\uB.pas');
    FRec.Add('M1 the token in B''s inactive branch drops the rename in every project', Now = Hs, O.Both);
    FRec.Add('M2 the plan names project B and [no-ref-occurrence]', C4Rx(O.Both, 'dropped') and C4Rx(O.Both, 'project B: .*no-ref-occurrence'), O.Both);
    TT3s4.PutAscii(R5 + '\B\uB.pas', TT3s4.Lines(['unit uB;', '', 'interface', '', 'uses', '  uShared;', '', 'function Get: Integer;', '', 'implementation', '', 'function Get: Integer;', 'begin',
      '  Result:= My_Const;', 'end;', '', 'end.']));
    O:= Fix(Op, ['lint', '--file', R5 + '\shared\uShared.pas'], R5, 'A', 'const-casing', ['--fix', '--apply', '--no-compile-gate']);
    T:= TT3s4.Txt(R5 + '\shared\uShared.pas') + TT3s4.Txt(R5 + '\A\uA.pas') + TT3s4.Txt(R5 + '\B\uB.pas');
    FRec.Add('M3 control: with B clean the rename lands in the unit and both projects', (C4Cnt(T, 'My_Const') = 0) and (C4Cnt(T, 'MyConst') = 3), O.Both);  // dl:ok magic-literal@2e53 -- REVIEWED 2026-12-05 DTEST3: expected fixture line number or literal copied from the runner check
  finally
    SetEnvironmentVariable(MANIFEST_ENV, nil);
    Fx.Free;
  end;
end;

procedure TDLT3s4RenameOtherPathsTest.TearDownFixture;
begin
  FRec.Free;
end;

procedure TDLT3s4RenameOtherPathsTest.T1RenameOtherPathsCheck(const pId: string);
begin
  FRec.AssertCheck(pId);
end;

initialization
  TC4Registry.Add('T1RenameOtherPathsCheck', ['F1 fixture indexed', 'N1 Width is left whole: the declaration and both reads keep the old name',
    'N2 the run names why: skipped (not-proved), [no-ref-occurrence]', 'N3 control: Height -> FHeight everywhere in the same run',
    'N4 xv -> pXv is refused: the routine reads the global pXv, and it would compile', 'N5 the run names [capture-local]', 'N6 control: yv -> pYv in header, body and interface',
    'N7 doIt -> DoIt is written over the inactive-branch token: case only, nothing to prove', 'N8 --fix-line (the IDE''s single fix): refused with the reason, nothing written',
    'M1 the token in B''s inactive branch drops the rename in every project', 'M2 the plan names project B and [no-ref-occurrence]',
    'M3 control: with B clean the rename lands in the unit and both projects']);
  TDUnitX.RegisterTestFixture(TDLT3s4RenameOtherPathsTest);

end.
