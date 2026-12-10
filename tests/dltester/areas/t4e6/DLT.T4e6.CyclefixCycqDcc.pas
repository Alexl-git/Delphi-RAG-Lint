unit DLT.T4e6.CyclefixCycqDcc;

/// <summary>Twin of run_cyclefix_cycq_dcc.ps1 (lane cycq, 1.44): Q1 a qualified R1 routine and the shapes that shadow it, Q2
/// `is` / `as` against an interface or an alias, Q3 a constant named qualified in a subrange -- sound shapes proved by --apply +
/// an independent msbuild + stdout byte-identical to the untouched build, the others refused up front without a byte written.</summary>
/// <remarks>FIXDCC: every msbuild goes through TT4e6.GatedBat (the runner's own bat lines: cd + msbuild /v:minimal) and every
/// `cycles --fix --apply` through TT4eDcc.GatedRun on TDLPaths.EngineExe; plan / dry-run / index verbs run in process (stdout
/// only) on a scratch DB per lab. Labs are written as New-Lab does (units, Lab.dpr, Lab.dproj from the qualparta template) in a
/// TT4e6Fx scratch folder. The q2d loop over four left operands expands to four ids. 41 checks -> 41 tests. SKIP (no rsvars.bat)
/// passes every id with the runner's SKIP text; an exception (the gate timing out) fails the rest as "not reached".
/// Category t4e6.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T2c4.Common;

type
  /// <summary>run_cyclefix_cycq_dcc.ps1 twin.</summary>
  [TestFixture]
  [Category('t4e6')]
  TDLT4e6CyclefixCycqDccTest = class
  strict private
    FRec: TC4Rec;
    FSkip: string;
  public
    /// <summary>Runs the whole runner once (gated builds) and records every check.</summary>
    [SetupFixture] procedure SetupFixture;
    /// <summary>Frees the recorder.</summary>
    [TearDownFixture] procedure TearDownFixture;
    /// <summary>One test per Check of the runner.</summary>
    /// <param name="pId">Check id.</param>
    [Test]
    [TestCaseProvider('DLTC4Checks')]
    procedure TT4e6CyclefixCycqDccCheck(const pId: string);
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  System.JSON,
  System.Hash,
  System.StrUtils,
  System.RegularExpressions,
  System.Generics.Collections,
  DLT.Process,
  DLT.Paths,
  DLT.T4e.Dcc,  // dl:ok uses-global-census@d704 -- REVIEWED 2026-12-08 DTEST4E-LINT: test twin: build helpers use t4e_rsvars / t4e_build_timeout_ms from DLT.T4e.Dcc by design, not a travels-together pair
  DLT.T4e6.Common;

const
  FIX_TIMEOUT = '600';
  NO_EXE = '<no exe>';
  ERROR_RX = '(?m)^.*\b(error|fatal) [EF]\d{4}\b.*$';
  CRLF = #13#10;
  TMPL = 'tests\fixtures\cyclefix\qualparta\QualPartA.dproj';
  APPLY_SUFFIX = ' --apply exit 0 no refusal; builds; stdout byte-identical';

type
  ECycTwin = class(Exception);

  TLabSpec = record
    Names: TArray<string>;
    Texts: TArray<string>;
    Main: string;
  end;

  TCycProj = record
    Root: string;
    Dproj: string;
    Db: string;
    Name: string;
  end;

  TCycFix = record
    Code: Integer;
    Out: string;
    Kinds: TArray<string>;
    Reasons: string;
    function Has(const pKind: string): Boolean;
    function Detail: string;
  end;

  TCycBuild = record
    Ok: Boolean;
    Errors: string;
  end;

  TCycLab = class
  strict private
    FFx: TT4e6Fx;
    FRec: TC4Rec;
    FIds: TArray<string>;
    FN: Integer;
  public
    constructor Create(pFx: TT4e6Fx; pRec: TC4Rec; const pIds: TArray<string>);
    function OutOnly(const pArgs: array of string): string;
    procedure Check(const pKey: string; pOk: Boolean; const pDetail: string = '');
    function NewLab(const pSpec: TLabSpec): TCycProj;
    function RunFix(const pP: TCycProj; const pExtra: array of string): TCycFix;
    function Plan(const pP: TCycProj): string;
    function Build(const pP: TCycProj): TCycBuild;
    function Prog(const pP: TCycProj): string;
    function ProveApply(const pTag: string; const pSpec: TLabSpec): TCycProj;
    function ProveRefused(const pTag: string; const pSpec: TLabSpec; const pKind, pNames: string): TCycProj;
  end;

function Crlf2(const pText: string): string;
begin
  Result:= pText.Replace(CRLF, #10).Replace(#10, CRLF);
end;

function ReadAscii(const pPath: string): string;
begin
  Result:= TFile.ReadAllText(pPath, TEncoding.ASCII);
end;

/// Write-Src: 7-bit ASCII, every line break CRLF.
procedure WriteSrc(const pPath, pText: string);
begin
  TFile.WriteAllText(pPath, Crlf2(pText), TEncoding.ASCII);
end;

function IsSrc(const pPath: string): Boolean;
begin
  Result:= MatchText(TPath.GetExtension(pPath), ['.pas', '.dpr', '.dproj']);
end;

/// Get-SrcHash: name=SHA256 of every .pas/.dpr/.dproj of a folder, sorted by name.
function SrcHash(const pDir: string): string;  // dl:ok duplicate-code@3783 -- REVIEWED 2026-12-08 DTEST4E-LINT: DUnitX test twin: near-identical Setup/assert blocks mirror the runner scenario by scenario; a shared helper would hide which scenario a failure belongs to
begin
  var Files: TArray<string>:= TDirectory.GetFiles(pDir);
  TArray.Sort<string>(Files);
  var Parts: TArray<string>:= [];
  for var F: string in Files do
    if IsSrc(F) then
      Parts:= Parts + [TPath.GetFileName(F) + '=' + THashSHA2.GetHashStringFromFile(F)];
  Result:= string.Join(';', Parts);
end;

function MkSpec(const pNames, pTexts: array of string; const pMain: string): TLabSpec;
begin
  if Length(pNames) <> Length(pTexts) then
    raise ECycTwin.Create('twin defect: MkSpec names and texts differ in length');
  Result.Names:= [];
  Result.Texts:= [];
  for var I: Integer:= 0 to High(pNames) do
  begin
    Result.Names:= Result.Names + [pNames[I]];
    Result.Texts:= Result.Texts + [pTexts[I]];
  end;
  Result.Main:= pMain;
end;

function RefusedId(const pTag, pKind: string): string;
begin
  Result:= pTag + ' is legal Delphi, refused ' + pKind + ' up front, writes nothing';
end;

{ TCycFix }

function TCycFix.Has(const pKind: string): Boolean;
begin
  Result:= MatchText(pKind, Kinds);
end;

function TCycFix.Detail: string;
begin
  Result:= 'exit=' + Code.ToString + ' kinds=' + string.Join(',', Kinds);
end;

{ TCycLab }

constructor TCycLab.Create(pFx: TT4e6Fx; pRec: TC4Rec; const pIds: TArray<string>);
begin
  inherited Create;
  FFx:= pFx;
  FRec:= pRec;
  FIds:= pIds;
end;

procedure TCycLab.Check(const pKey: string; pOk: Boolean; const pDetail: string);
begin
  var I: Integer:= FRec.Count;
  if (I > High(FIds)) or not FIds[I].StartsWith(pKey) then
    raise ECycTwin.Create('twin defect: check ' + pKey + ' recorded out of order (next id #' + I.ToString + ')');
  FRec.Add(FIds[I], pOk, pDetail);
end;

function TCycLab.OutOnly(const pArgs: array of string): string;
begin
  FFx.OutOnly:= True;
  try
    Result:= FFx.Run(pArgs).Out;
  finally
    FFx.OutOnly:= False;
  end;
end;

function TCycLab.NewLab(const pSpec: TLabSpec): TCycProj;
begin
  Inc(FN);
  Result.Root:= FFx.P('p' + FN.ToString);
  TDirectory.CreateDirectory(Result.Root);
  var Uses_: TArray<string>:= [];
  var Refs: TArray<string>:= [];
  for var I: Integer:= 0 to High(pSpec.Names) do
  begin
    WriteSrc(TPath.Combine(Result.Root, pSpec.Names[I] + '.pas'), pSpec.Texts[I]);
    Uses_:= Uses_ + ['  ' + pSpec.Names[I] + ' in ''' + pSpec.Names[I] + '.pas'''];
    Refs:= Refs + ['<DCCReference Include="' + pSpec.Names[I] + '.pas"/>'];
  end;
  WriteSrc(TPath.Combine(Result.Root, 'Lab.dpr'), 'program Lab;'#10#10'{$APPTYPE CONSOLE}'#10#10'uses'#10 +
    string.Join(','#10, Uses_) + ';'#10#10'begin'#10'  ' + pSpec.Main + #10'end.'#10);
  var D: string:= ReadAscii(TDLPaths.Repo(TMPL)).Replace('QualPartA', 'Lab');
  D:= TRegEx.Replace(D, '<DCCReference Include="QpB.pas"/>\s*<DCCReference Include="QpA.pas"/>\s*<DCCReference Include="QpC.pas"/>',
    string.Join(CRLF + '        ', Refs));
  Result.Name:= 'Lab';
  Result.Dproj:= TPath.Combine(Result.Root, 'Lab.dproj');
  TFile.WriteAllText(Result.Dproj, D, TEncoding.ASCII);
  Result.Db:= Result.Root + '.sqlite';
  FFx.Run(['index', '--project', Result.Dproj, '--db', Result.Db, '--library-db', 'none']);
end;

function TCycLab.RunFix(const pP: TCycProj; const pExtra: array of string): TCycFix;  // dl:ok duplicate-code@7346 -- REVIEWED 2026-12-08 DTEST4E-LINT: DUnitX test twin: near-identical Setup/assert blocks mirror the runner scenario by scenario; a shared helper would hide which scenario a failure belongs to
begin
  var A: TArray<string>:= ['cycles', '--fix', '--build-timeout', FIX_TIMEOUT, '--project', pP.Dproj, '--db', pP.Db,
    '--library-db', 'none', '--format', 'json'];
  var Compiles: Boolean:= False;
  for var X: string in pExtra do
  begin
    A:= A + [X];
    if X = '--apply' then
      Compiles:= True;
  end;
  if Compiles then
  begin
    var R: TDLProcResult:= TT4eDcc.GatedRun(TDLPaths.EngineExe, A, FFx.Work);
    Result.Code:= R.ExitCode;
    Result.Out:= R.StdOut;
  end
  else
  begin
    FFx.OutOnly:= True;
    try
      var R: TC4Res:= FFx.Run(A);
      Result.Code:= R.Code;
      Result.Out:= R.Out;
    finally
      FFx.OutOnly:= False;
    end;
  end;
  Result.Kinds:= [];
  var Why: TArray<string>:= [];
  var J: TJSONValue:= TJSONValue.ParseJSONValue(Result.Out.Trim);
  try
    if J <> nil then
    begin
      for var C: TJSONObject in C4Objs(J, 'cycles') do
        for var X: TJSONObject in C4Objs(C, 'refusals') do
        begin
          Result.Kinds:= Result.Kinds + [C4Str(X, 'kind')];
          Why:= Why + [C4Str(X, 'kind') + ': ' + C4Str(X, 'reason')];
        end;
      for var X: TJSONObject in C4Objs(J, 'refusals') do
      begin
        Result.Kinds:= Result.Kinds + [C4Str(X, 'kind')];
        Why:= Why + [C4Str(X, 'kind') + ': ' + C4Str(X, 'reason')];
      end;
    end;
  finally
    J.Free;
  end;
  Result.Reasons:= string.Join(' || ', Why);
end;

function TCycLab.Plan(const pP: TCycProj): string;
begin
  Result:= OutOnly(['cycles', '--plan', '--project', pP.Dproj, '--db', pP.Db, '--library-db', 'none']);
end;

function TCycLab.Build(const pP: TCycProj): TCycBuild;  // dl:ok duplicate-code@97f9 -- REVIEWED 2026-12-08 DTEST4E-LINT: DUnitX test twin: near-identical Setup/assert blocks mirror the runner scenario by scenario; a shared helper would hide which scenario a failure belongs to
begin
  var R: TDLProcResult:= TT4e6.GatedBat(FFx.Work, ['cd /d "' + pP.Root + '"',
    'msbuild /t:Build /p:Config=Debug /p:Platform=Win64 /v:minimal "' + pP.Dproj + '" 2>&1']);
  var Text: string:= R.Both;
  var Errs: TArray<string>:= [];
  for var M: TMatch in TRegEx.Matches(Text, ERROR_RX) do
    if not MatchStr(M.Value.Trim, Errs) then
      Errs:= Errs + [M.Value.Trim];
  Result.Ok:= C4Rx(Text, 'BUILD_EXITCODE=0') and (Length(Errs) = 0);
  Result.Errors:= string.Join(' | ', Errs);
end;

function TCycLab.Prog(const pP: TCycProj): string;  // dl:ok method-could-be-static@53e0 -- REVIEWED 2026-12-06 DTEST4E t4e6: the twin keeps the runner script order and shape so twin and runner read side by side
begin
  var Exe: string:= TPath.Combine(pP.Root, 'Win64\Debug\' + pP.Name + '.exe');
  if not TFile.Exists(Exe) then
    Exit(NO_EXE);
  Result:= TDLProcess.Run(Exe, [], TPath.GetDirectoryName(Exe)).StdOut;
end;

function TCycLab.ProveApply(const pTag: string; const pSpec: TLabSpec): TCycProj;
begin
  var Base: TCycProj:= NewLab(pSpec);
  var B0: TCycBuild:= Build(Base);
  var Out0: string:= Prog(Base);
  Result:= NewLab(pSpec);
  var A: TCycFix:= RunFix(Result, ['--apply']);
  var B1: TCycBuild:= Build(Result);
  var Out1: string:= Prog(Result);
  var Applied: Boolean:= (A.Code = 0) and (Length(A.Kinds) = 0);
  var SameOut: Boolean:= (Out0 <> NO_EXE) and (Out1 = Out0);
  Check(pTag, B0.Ok and Applied and B1.Ok and SameOut,
    'base=[' + B0.Errors + '] ' + A.Detail + ' ' + A.Reasons + ' build=[' + B1.Errors + '] before=[' + Out0 + '] after=[' +
    Out1 + ']');
end;

function TCycLab.ProveRefused(const pTag: string; const pSpec: TLabSpec; const pKind, pNames: string): TCycProj;
begin
  var Base: TCycProj:= NewLab(pSpec);
  var B0: TCycBuild:= Build(Base);
  Result:= NewLab(pSpec);
  var H0: string:= SrcHash(Result.Root);
  var A: TCycFix:= RunFix(Result, ['--apply']);
  var KindOk: Boolean:= A.Has(pKind) and not A.Has('compile-error') and C4Rx(A.Reasons, pNames);
  Check(pTag, B0.Ok and (A.Code = 1) and KindOk and (SrcHash(Result.Root) = H0),'base=[' + B0.Errors + '] ' + A.Detail + ' ' + A.Reasons);
end;

{ the units of the runner }

const
  D_STD = 'unit DUnit;'#10#10'interface'#10#10'const'#10'  cMax = 5;'#10#10'procedure Foo(pA: Integer);'#10#10'implementation'#10#10 +
    'uses'#10'  CUnit;'#10#10'procedure Foo(pA: Integer);'#10'begin'#10'  Writeln(''D.Foo '', pA);'#10'  TCCls.Create.Free;'#10 +
    'end;'#10#10'end.';
  D_OVER = 'unit DUnit;'#10#10'interface'#10#10'procedure Foo(pA: Integer); overload;'#10'procedure Foo(pA, pB: Integer); overload;' +
    #10#10'implementation'#10#10'uses'#10'  CUnit;'#10#10'procedure Foo(pA: Integer);'#10'begin'#10'  Writeln(''D.Foo1 '', pA);'#10 +
    '  TCCls.Create.Free;'#10'end;'#10#10'procedure Foo(pA, pB: Integer);'#10'begin'#10'  Writeln(''D.Foo2 '', pA, pB);'#10 +
    'end;'#10#10'end.';
  E_FOO = 'unit EUnit;'#10#10'interface'#10#10'procedure Foo(pA: Integer);'#10#10'implementation'#10#10 +
    'procedure Foo(pA: Integer);'#10'begin'#10'  Writeln(''E.Foo '', pA);'#10'end;'#10#10'end.';
  E_BASE = 'unit EUnit;'#10#10'interface'#10#10'type'#10'  TEBase = class'#10'  public'#10'    procedure Foo(pA: Integer);'#10 +
    '  end;'#10#10'implementation'#10#10'procedure TEBase.Foo(pA: Integer);'#10'begin'#10'  Writeln(''inherited '', pA);'#10 +
    'end;'#10#10'end.';
  OTHER = 'procedure Other;'#10'begin'#10'  Foo(3);'#10'end;'#10#10;
  NEST = 'procedure TCCls.Run;'#10'  procedure Foo(pA: Integer);'#10'  begin'#10'    Writeln(''local '', pA);'#10'  end;'#10 +
    'begin'#10'  Other;'#10;
  METH = 'procedure TCCls.Foo(pA: Integer);'#10'begin'#10'  Writeln(''meth '', pA);'#10'end;'#10#10'procedure TCCls.Run;'#10 +
    'begin'#10'  Other;'#10;
  FOO_M = '    procedure Foo(pA: Integer);';
  QUAL_RUN = 'procedure TCCls.Run;'#10'begin'#10'  Foo(1);'#10'  DUnit.Foo(2);'#10'end;';
  MAKE = 'procedure TPOne.Make;'#10'var'#10'  A: TUiA;'#10'begin'#10'  A := TUiA.Create(nil);'#10'  Writeln(A.Check(Self));'#10 +
    '  A.Free;'#10'end;';
  UIB_INTF = 'unit UiB;'#10#10'interface'#10#10'uses'#10'  System.Classes;'#10#10'type'#10'  TPOne = class;'#10#10 +
    '  IFoo = interface'#10'    [''{8B7C3A10-1D2E-4F50-9A61-0123456789AB}'']'#10'    function Me: TPOne;'#10'  end;'#10#10 +
    '  TPOne = class(TInterfacedObject, IFoo)'#10'  public'#10'    procedure Make;'#10'    function Me: TPOne;'#10'  end;'#10#10 +
    'procedure BRun;'#10#10'implementation'#10#10'uses'#10'  UiA;'#10#10'function TPOne.Me: TPOne;'#10'begin'#10 +
    '  Result := Self;'#10'end;'#10#10 + MAKE + #10#10'procedure BRun;'#10'begin'#10'  TPOne.Create.Make;'#10'end;'#10#10'end.'#10;
  UIB_AL = 'unit UiB;'#10#10'interface'#10#10'uses'#10'  System.Classes;'#10#10'type'#10'  TPOne = class(TComponent)'#10 +
    '  public'#10'    procedure Make;'#10'  end;'#10#10'  TAlias = TPOne;'#10#10'procedure BRun;'#10#10'implementation'#10#10 +
    'uses'#10'  UiA;'#10#10 + MAKE + #10#10'procedure BRun;'#10'begin'#10'  TPOne.Create(nil).Make;'#10'end;'#10#10'end.'#10;
  Q2D_LHS: array[0..3] of string = ('TObject', 'TInterfacedObject', 'IInterface', 'TComponent');
  AS_IFOO = '(Sender as IFoo) <> nil';

function DTwo: string;
begin
  Result:= D_STD.Replace('procedure Foo(pA: Integer);'#10#10'implementation',
    'procedure Foo(pA: Integer);'#10'procedure Bar;'#10#10'implementation').Replace('end.',
    'procedure Bar;'#10'begin'#10'  Writeln(''bar'');'#10'end;'#10#10'end.');
end;

function UiBMov: string;
begin
  Result:= UIB_INTF.Replace('function Me: TPOne;', 'function Val: Integer;').Replace(
    'function TPOne.Val: Integer;'#10'begin'#10'  Result := Self;', 'function TPOne.Val: Integer;'#10'begin'#10'  Result := 1;').Replace(
    '  TPOne = class;'#10#10, '').Replace('function TPOne.Me: TPOne;', 'function TPOne.Val: Integer;').Replace(
    'Result := Self;', 'Result := 1;');
end;

function CU(const pMember, pImpl: string; const pImplUses: string = 'DUnit'; const pAncestor: string = '';
  const pIntfUses: string = ''): string;
begin
  var Iu: string:= (if pIntfUses <> '' then 'uses'#10'  ' + pIntfUses + ';'#10#10 else '');
  var Anc: string:= (if pAncestor <> '' then '(' + pAncestor + ')' else '');
  Result:= 'unit CUnit;'#10#10'interface'#10#10 + Iu + 'type'#10'  TCCls = class' + Anc + #10'  public'#10'    procedure Run;'#10 +
    pMember + #10'  end;'#10#10'procedure CRun;'#10#10'implementation'#10#10'uses'#10'  ' + pImplUses + ';'#10#10 + pImpl +
    #10#10'procedure CRun;'#10'begin'#10'  with TCCls.Create do'#10'  begin'#10'    Run;'#10'    Free;'#10'  end;'#10'end;'#10#10 +
    'end.'#10;
end;

function R1Spec(const pC, pD, pE: string): TLabSpec;
begin
  Result:= (if pE <> '' then MkSpec(['CUnit', 'DUnit', 'EUnit'], [pC, pD, pE], 'CRun;')
    else MkSpec(['CUnit', 'DUnit'], [pC, pD], 'CRun;'));
end;

function UiAOf(const pSender, pTest: string): string;
begin
  Result:= 'unit UiA;'#10#10'interface'#10#10'uses'#10'  System.Classes;'#10#10'type'#10'  TUiA = class(TComponent)'#10 +
    '  public'#10'    function Check(Sender: ' + pSender + '): Boolean;'#10'  end;'#10#10'implementation'#10#10'uses'#10 +
    '  UiB;'#10#10'function TUiA.Check(Sender: ' + pSender + '): Boolean;'#10'begin'#10'  Result := ' + pTest + ';'#10 +
    'end;'#10#10'end.'#10;
end;

function UiSpec(const pA, pB: string): TLabSpec;
begin
  Result:= MkSpec(['UiA', 'UiB'], [pA, pB], 'BRun;');
end;

function BOf(const pDecl: string): string;
begin
  Result:= 'unit BUnit;'#10#10'interface'#10#10'const'#10 + pDecl + #10#10'procedure Touch;'#10#10'implementation'#10#10'uses'#10 +
    '  AUnit;'#10#10'procedure Touch;'#10'begin'#10'  Writeln(High(TArr));'#10'end;'#10#10'end.'#10;
end;

function AOf(const pDecl: string): string;
begin
  Result:= 'unit AUnit;'#10#10'interface'#10#10'uses'#10'  BUnit;'#10#10 + pDecl + #10#10'implementation'#10#10'end.'#10;
end;

function Q3Spec(const pA, pB: string): TLabSpec;
begin
  Result:= MkSpec(['AUnit', 'BUnit'], [AOf(pA), BOf(pB)], 'Touch;');
end;

{ the runner }

const
  T_Q1 = 'q1 bare + qualified';
  T_Q1B = 'q1b a lower-case qualifier';
  T_Q1C = 'q1c qualified, as an assignment value';
  T_Q3A = 'q3a overloads: the qualified call has the bound overload''s count';
  T_Q4A = 'q4a a nested routine Foo';
  T_Q5A = 'q5a a method Foo';
  T_Q5B = 'q5b an inherited method Foo, bare, in another unit';
  T_Q5C = 'q5c a with body whose receiver has Foo';
  T_Q10A = 'q10a another unit declares Foo, listed first';
  T_PC2 = 'pc2 R.DUnit.Foo is a member chain, no qualifier';
  T_Q4B = 'q4b a nested routine Foo on the qualified call''s line';
  T_Q5D = 'q5d a method Foo on the qualified call''s line';
  T_Q13 = 'q13 a parameter named Foo';
  T_Q9 = 'q9 a local variable named like the unit';
  T_Q8A = 'q8a the consumer declares FooPtr: it would win over the pointer';
  T_Q8B = 'q8b the class has a method FooPtr';
  T_Q3B = 'q3b overloads: the qualified call is the OTHER overload';
  T_Q6 = 'q6 the consumer''s own Foo: only the qualified call needs the unit';
  T_Q11 = 'q11 a second routine qualified';
  T_Q2A = 'q2a Sender as IFoo, IFoo names a class with bodies';
  T_Q2B = 'q2b Sender is TAlias, TAlias names a class of its unit';
  T_Q2C = 'q2c Sender as IFoo, IFoo names nothing of its unit: it moves';
  T_Q3A2 = 'q3a array[0..BUnit.cMax], only cOther moves: the entry stays';
  T_Q3B2 = 'q3b cMax moves anyway (bare too): the text follows it';
  T_Q3C = 'q3c R1: a case label 0..DUnit.cMax moves with the edge';
  T_PC3 = 'pc3 array[0 .. BUnit.cMax], spelled with spaces, the same refusal';
  T_Q3D = 'q3d nothing but the qualified name';
  K_SHADOW = 'name-shadowed';
  K_DUP = 'duplicate-identifier';
  K_COUPLING = 'coupling-remains';
  RX_SHADOW_LINE = 'name-shadowed.*line \d+';
  RX_DUP = 'duplicate-identifier.*FooPtr';
  RX_COUPLING = 'coupling|interface';

function Q2dId(const pLhs: string): string;
begin
  Result:= 'q2d Sender is IFoo with Sender: ' + pLhs + ' does not compile (E2015)';
end;

function Ids: TArray<string>;
begin
  Result:= [T_Q1 + APPLY_SUFFIX, 'q1 the qualified call reads FooPtr(2)', T_Q1B + APPLY_SUFFIX, T_Q1C + APPLY_SUFFIX,
    T_Q3A + APPLY_SUFFIX, T_Q4A + APPLY_SUFFIX, 'q4a the local call still reads Foo(1)',
    'pc1 the wrong binding builds and its stdout differs: the proof can fail', T_Q5A + APPLY_SUFFIX, T_Q5B + APPLY_SUFFIX,
    T_Q5C + APPLY_SUFFIX, T_Q10A + APPLY_SUFFIX,
    'q10b another unit declares Foo, listed last: the gate refuses, nothing written',
    'q10c the dry run already refuses coupling-remains naming DUnit.Foo', T_PC2 + APPLY_SUFFIX];
  Result:= Result + [RefusedId(T_Q4B, K_SHADOW), RefusedId(T_Q5D, K_SHADOW), RefusedId(T_Q13, K_SHADOW),
    RefusedId(T_Q9, K_SHADOW), RefusedId(T_Q8A, K_DUP), RefusedId(T_Q8B, K_DUP), RefusedId(T_Q3B, 'overloaded-routine'),
    RefusedId(T_Q6, 'edge-still-used'), RefusedId(T_Q11, 'qualified-ref')];
  Result:= Result + [RefusedId(T_Q2A, K_COUPLING), 'q2a the edge says other-ref, naming the interface and its line',
    RefusedId(T_Q2B, K_COUPLING), 'q2b the edge says other-ref, naming the alias and its line', T_Q2C + APPLY_SUFFIX];
  for var L: string in Q2D_LHS do
    Result:= Result + [Q2dId(L)];
  Result:= Result + [RefusedId(T_Q3A2, K_COUPLING), 'q3a the plan keeps the entry, naming cMax', T_Q3B2 + APPLY_SUFFIX,
    'q3b reads array[0..BUnit.Untangle.cMax]', T_Q3C + APPLY_SUFFIX, 'q3c reads 0..DUnit.Untangle.cMax',
    RefusedId(T_PC3, K_COUPLING), RefusedId(T_Q3D, K_COUPLING)];
end;

function CUnitText(const pP: TCycProj): string;
begin
  Result:= ReadAscii(TPath.Combine(pP.Root, 'CUnit.pas'));
end;

procedure Steps(pLab: TCycLab);
begin
  // ---------------------------------------------------------------- Q1 sound shapes
  var P: TCycProj:= pLab.ProveApply(T_Q1, R1Spec(CU('', QUAL_RUN), D_STD, ''));
  var T: string:= CUnitText(P);
  pLab.Check('q1 the qualified', T.Contains('  FooPtr(2);') and not T.Contains('DUnit.Foo'), T);
  pLab.ProveApply(T_Q1B, R1Spec(CU('', 'procedure TCCls.Run;'#10'begin'#10'  Foo(1);'#10'  dunit.foo(2);'#10'end;'), D_STD, ''));
  pLab.ProveApply(T_Q1C, R1Spec(CU('', 'type'#10'  TP = procedure(pA: Integer);'#10#10'procedure TCCls.Run;'#10'var'#10 +
    '  P: TP;'#10'begin'#10'  P := Foo;'#10'  P(1);'#10'  P := DUnit.Foo;'#10'  P(2);'#10'end;'), D_STD, ''));
  pLab.ProveApply(T_Q3A, R1Spec(CU('', QUAL_RUN), D_OVER, ''));

  // ---------------------------------------------------------------- Q1 a same-named routine on ANOTHER line
  var Sep: TLabSpec:= R1Spec(CU('', OTHER + NEST + '  Foo(1);'#10'  DUnit.Foo(2);'#10'end;'), D_STD, '');
  P:= pLab.ProveApply(T_Q4A, Sep);
  T:= CUnitText(P);
  pLab.Check('q4a the local', T.Contains('  Foo(1);') and T.Contains('  FooPtr(2);'), T);
  // pc1: the same unit with the unsound rewrite written by hand builds and prints something else
  var Bad: TCycProj:= pLab.NewLab(Sep);
  var B: TCycBuild:= pLab.Build(Bad);
  var Good: string:= pLab.Prog(Bad);
  var Src: string:= TPath.Combine(Bad.Root, 'CUnit.pas');
  WriteSrc(Src, ReadAscii(Src).Replace('  Foo(1);'#13#10'  DUnit.Foo(2);', '  DUnit.Foo(1);'#13#10'  DUnit.Foo(2);'));
  var B2: TCycBuild:= pLab.Build(Bad);
  var Worse: string:= pLab.Prog(Bad);
  pLab.Check('pc1 the wrong', B.Ok and B2.Ok and (Good <> Worse), 'good=[' + Good + '] worse=[' + Worse + ']');
  pLab.ProveApply(T_Q5A, R1Spec(CU(FOO_M, OTHER + METH + '  Foo(1);'#10'  DUnit.Foo(2);'#10'end;'), D_STD, ''));
  pLab.ProveApply(T_Q5B, R1Spec(CU('', OTHER + 'procedure TCCls.Run;'#10'begin'#10'  Other;'#10'  Foo(1);'#10'end;', 'DUnit',
    'TEBase', 'EUnit'), D_STD, E_BASE));
  pLab.ProveApply(T_Q5C, R1Spec(CU('', 'procedure TCCls.Run;'#10'var'#10'  B: TEBase;'#10'begin'#10'  B := TEBase.Create;'#10 +
    '  Foo(3);'#10'  with B do Foo(1);'#10'  with B do DUnit.Foo(2);'#10'  B.Free;'#10'end;', 'DUnit, EUnit'), D_STD, E_BASE));
  pLab.ProveApply(T_Q10A, R1Spec(CU('', QUAL_RUN, 'EUnit, DUnit'), D_STD, E_FOO));
  // q10b: bare Foo is EUnit's; the plan fails the compile gate today: safe, never a changed program
  P:= pLab.NewLab(R1Spec(CU('', QUAL_RUN, 'DUnit, EUnit'), D_STD, E_FOO));
  var H0: string:= SrcHash(P.Root);
  var A: TCycFix:= pLab.RunFix(P, ['--apply']);
  pLab.Check('q10b ', (A.Code = 1) and (SrcHash(P.Root) = H0), A.Detail + ' ' + A.Reasons);
  A:= pLab.RunFix(P, ['--no-compile']);
  pLab.Check('q10c ', (A.Code = 1) and A.Has(K_COUPLING) and C4Rx(A.Reasons, 'DUnit\.Foo'), A.Detail + ' ' + A.Reasons);
  pLab.ProveApply(T_PC2, R1Spec(CU('', 'type'#10'  TIn = record'#10'    procedure Foo(pA: Integer);'#10'  end;'#10 +
    '  TOut = record'#10'    DUnit: TIn;'#10'  end;'#10#10'procedure TIn.Foo(pA: Integer);'#10'begin'#10'  Writeln(''rec '', pA);'#10 +
    'end;'#10#10'procedure TCCls.Run;'#10'var'#10'  R: TOut;'#10'begin'#10'  Foo(1);'#10'  R.DUnit.Foo(2);'#10'end;'), D_STD, ''));

  // ---------------------------------------------------------------- Q1 unsound or impossible shapes refuse
  pLab.ProveRefused(T_Q4B, R1Spec(CU('', OTHER + NEST + '  Foo(1); DUnit.Foo(2);'#10'end;'), D_STD, ''), K_SHADOW,
    RX_SHADOW_LINE);
  pLab.ProveRefused(T_Q5D, R1Spec(CU(FOO_M, OTHER + METH + '  Foo(1); DUnit.Foo(2);'#10'end;'), D_STD, ''), K_SHADOW,
    RX_SHADOW_LINE);
  pLab.ProveRefused(T_Q13, R1Spec(CU('', 'procedure Other(Foo: Integer);'#10'begin'#10'  DUnit.Foo(Foo);'#10'end;'#10#10 +
    'procedure TCCls.Run;'#10'begin'#10'  Foo(1);'#10'  Other(5);'#10'end;'), D_STD, ''), K_SHADOW, RX_SHADOW_LINE);
  pLab.ProveRefused(T_Q9, R1Spec(CU('', 'type'#10'  TRec = record'#10'    procedure Foo(pA: Integer);'#10'  end;'#10#10 +
    'procedure TRec.Foo(pA: Integer);'#10'begin'#10'  Writeln(''rec '', pA);'#10'end;'#10#10'procedure TCCls.Run;'#10'var'#10 +
    '  DUnit: TRec;'#10'begin'#10'  Foo(1);'#10'  DUnit.Foo(2);'#10'end;'), D_STD, ''), K_SHADOW, 'name-shadowed.*DUnit');
  pLab.ProveRefused(T_Q8A, R1Spec(CU('', 'procedure FooPtr(pA: Integer);'#10'begin'#10'  Writeln(''own ptr '', pA);'#10'end;' +
    #10#10'procedure TCCls.Run;'#10'begin'#10'  Foo(1);'#10'  FooPtr(9);'#10'end;'), D_STD, ''), K_DUP, RX_DUP);
  pLab.ProveRefused(T_Q8B, R1Spec(CU('    procedure FooPtr(pA: Integer);', 'procedure TCCls.FooPtr(pA: Integer);'#10'begin'#10 +
    '  Writeln(''meth ptr '', pA);'#10'end;'#10#10'procedure TCCls.Run;'#10'begin'#10'  Foo(1);'#10'end;'), D_STD, ''), K_DUP,
    RX_DUP);
  pLab.ProveRefused(T_Q3B, R1Spec(CU('', 'procedure TCCls.Run;'#10'begin'#10'  Foo(1);'#10'  DUnit.Foo(1, 2);'#10'end;'), D_OVER,
    ''), 'overloaded-routine', 'Foo');
  pLab.ProveRefused(T_Q6, R1Spec(CU('', 'procedure Foo(pA: Integer);'#10'begin'#10'  Writeln(''own '', pA);'#10'end;'#10#10 +
    QUAL_RUN), D_STD, ''), 'edge-still-used', 'still uses');
  pLab.ProveRefused(T_Q11, R1Spec(CU('', 'procedure TCCls.Run;'#10'begin'#10'  Foo(1);'#10'  Bar;'#10'  DUnit.Bar;'#10'end;'),
    DTwo, ''), 'qualified-ref', 'Bar');

  // ---------------------------------------------------------------- Q2
  P:= pLab.ProveRefused(T_Q2A, UiSpec(UiAOf('TInterfacedObject', AS_IFOO), UIB_INTF), K_COUPLING, 'TUiA');
  var Pl: string:= pLab.Plan(P);
  pLab.Check('q2a the edge', C4Rx(Pl, '`IFoo` \(no class\): refused: other-ref -- line \d+ tests or casts against `IFoo`'), Pl);
  P:= pLab.ProveRefused(T_Q2B, UiSpec(UiAOf('TObject', 'Sender is TAlias'), UIB_AL), K_COUPLING, 'TUiA');
  Pl:= pLab.Plan(P);
  pLab.Check('q2b the edge', C4Rx(Pl, '`TAlias` \(no class\): refused: other-ref -- line \d+ tests or casts against `TAlias`'),
    Pl);
  pLab.ProveApply(T_Q2C, UiSpec(UiAOf('TInterfacedObject', AS_IFOO), UiBMov));
  // X is <interface> cannot occur: the compiler refuses it for every left operand
  for var L: string in Q2D_LHS do
  begin
    var Pq: TCycProj:= pLab.NewLab(UiSpec(UiAOf(L, 'Sender is IFoo'), UIB_INTF.Replace('A.Check(Self)', 'True')));
    B:= pLab.Build(Pq);
    pLab.Check(Q2dId(L), not B.Ok and C4Rx(B.Errors, 'E2015'), B.Errors);
  end;

  // ---------------------------------------------------------------- Q3
  P:= pLab.ProveRefused(T_Q3A2, Q3Spec('const'#10'  cLocal = cOther;'#10#10'type'#10'  TArr = array[0..BUnit.cMax] of Integer;',
    '  cMax = 5;'#10'  cOther = 3;'), K_COUPLING, RX_COUPLING);
  Pl:= pLab.Plan(P);
  pLab.Check('q3a the plan', C4Rx(Pl, '(?m)^- `AUnit\.pas` / `BUnit`: \*\*keep\*\* it in the interface uses; that section ' +
    'still uses `cMax`'), Pl);
  P:= pLab.ProveApply(T_Q3B2, Q3Spec('const'#10'  cLocal = cMax;'#10#10'type'#10'  TArr = array[0..BUnit.cMax] of Integer;',
    '  cMax = 5;'));
  T:= ReadAscii(TPath.Combine(P.Root, 'AUnit.pas'));
  pLab.Check('q3b reads', T.Contains('array[0..BUnit.Untangle.cMax]'), T);
  P:= pLab.ProveApply(T_Q3C, R1Spec(CU('', 'procedure TCCls.Run;'#10'begin'#10'  Foo(1);'#10'  case 2 of'#10 +
    '    0..DUnit.cMax: Writeln(''in'');'#10'  end;'#10'end;'), D_STD, ''));
  T:= CUnitText(P);
  pLab.Check('q3c reads', T.Contains('0..DUnit.Untangle.cMax'), T);
  pLab.ProveRefused(T_PC3, Q3Spec('const'#10'  cLocal = cOther;'#10#10'type'#10'  TArr = array[0 .. BUnit.cMax] of Integer;',
    '  cMax = 5;'#10'  cOther = 3;'), K_COUPLING, RX_COUPLING);
  pLab.ProveRefused(T_Q3D, Q3Spec('type'#10'  TArr = array[0..BUnit.cMax] of Integer;', '  cMax = 5;'), K_COUPLING, RX_COUPLING);
end;

{ TDLT4e6CyclefixCycqDccTest }

procedure TDLT4e6CyclefixCycqDccTest.SetupFixture;  // dl:ok duplicate-code@f3d0 -- REVIEWED 2026-12-08 DTEST4E-LINT: DUnitX test twin: near-identical Setup/assert blocks mirror the runner scenario by scenario; a shared helper would hide which scenario a failure belongs to
begin
  FRec:= TC4Rec.Create;
  if not TT4eDcc.Available then
  begin
    FSkip:= 'SKIP: no rsvars.bat (' + T4E_RSVARS + ')';
    Exit;
  end;
  var All: TArray<string>:= Ids;
  if TDLPaths.EngineExe = '' then
  begin
    TT4e6.NotReached(FRec, All, 0, 'FATAL: exe not found');
    Exit;
  end;
  var Fx: TT4e6Fx:= TT4e6Fx.Create('t4e6cycq');
  try
    var Lab: TCycLab:= TCycLab.Create(Fx, FRec, All);
    try
      try
        Steps(Lab);
      except
        on E: Exception do
          TT4e6.NotReached(FRec, All, FRec.Count, 'the script stopped: ' + E.ClassName + ': ' + E.Message);
      end;
    finally
      Lab.Free;
    end;
  finally
    Fx.Free;
  end;
end;

procedure TDLT4e6CyclefixCycqDccTest.TearDownFixture;
begin
  FRec.Free;
end;

procedure TDLT4e6CyclefixCycqDccTest.TT4e6CyclefixCycqDccCheck(const pId: string);
begin
  if FSkip <> '' then
    Assert.Pass(FSkip);
  FRec.AssertCheck(pId);
end;

initialization
  TC4Registry.Add('TT4e6CyclefixCycqDccCheck', Ids);
  TDUnitX.RegisterTestFixture(TDLT4e6CyclefixCycqDccTest);

end.
