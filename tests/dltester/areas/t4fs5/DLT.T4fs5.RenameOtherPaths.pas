unit DLT.T4fs5.RenameOtherPaths;

/// <summary>Twin of run_rename_other_paths.ps1 (E-RENAME-OTHER-PATHS): the LSP rename and the lint --fix naming renames go through the same proof as `rename --apply`, not the bare edit builders. Each unsound rename (a read in an inactive {$IFDEF}: no-ref-occurrence; xv to pXv beside a global pXv: capture-local; Height to ClassName: new-name-in-library) is refused BY NAME, the positive controls (Height to Tall / FHeight, yv to pYv, the case-only Width to WIDTH and doIt to DoIt, the two-project shared unit once project B is clean) are still renamed, and a refused run writes nothing.</summary>
/// <remarks>17 checks as the runner (1:1). Spawned engine COPY with its own drag-lint.json naming only the scratch labs (TS4.Engine); the miniature library is tests\fixtures\refactor\rename\libstub indexed with --library-db none; every --apply says --no-compile-gate. The LSP arm is a scripted stdin session (TT4fRpc.LspSession with the lab DB and the library DB). No real DB. Category t4fs5.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T2c4.Common;

type
  /// <summary>run_rename_other_paths.ps1 twin.</summary>
  [TestFixture]
  [Category('t4fs5')]
  TDLT4fs5RenameOtherPathsTest = class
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
    procedure T1RenameOtherPathsLspCheck(const pId: string);
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  System.JSON,
  System.RegularExpressions,
  DLT.Paths,
  DLT.Process,
  DLT.T4f.Common,
  DLT.T4fs4.Common;

const
  ShapeLines: array[0..54] of string = ('unit uShape;', '', 'interface', '', 'type', '  TShape = class', '  private', '    Width: Integer;', '    Height: Integer;', '  public',
    '    function GetW: Integer;', '    function GetH: Integer;', '    procedure doIt;', '  end;', '', 'var', '  pXv: Integer;', '',
    'function UseCapture(xv: Integer): Integer;', 'function UseClean(yv: Integer): Integer;', '', 'implementation', '',
    'function TShape.GetW: Integer;', 'begin', '  {$IFDEF NEVER_DEFINED}', '  Result:= Width + 1;', '  {$ELSE}', '  Result:= Width;', '  {$ENDIF}', 'end;', '',
    'function TShape.GetH: Integer;', 'begin', '  Result:= Height;', 'end;', '',
    'procedure TShape.doIt;', 'begin', '  {$IFDEF NEVER_DEFINED}', '  doIt;', '  {$ENDIF}', 'end;', '',
    'function UseCapture(xv: Integer): Integer;', 'begin', '  Result:= xv + pXv;', 'end;', '',
    'function UseClean(yv: Integer): Integer;', 'begin', '  Result:= yv;', 'end;', '', 'end.');

function Lines(const pLines: array of string): string;
begin
  Result:= '';
  for var L: string in pLines do Result:= Result + L + #13#10;
end;

function Rx(const pText, pPattern: string): Boolean;
begin
  Result:= TRegEx.IsMatch(pText, pPattern, [roIgnoreCase]);
end;

function RxC(const pText, pPattern: string): Boolean;
begin
  Result:= TRegEx.IsMatch(pText, pPattern);
end;

function Txt(const pPath: string): string;
begin
  Result:= TFile.ReadAllText(pPath, TEncoding.ANSI);
end;

function EditCount(pV: TJSONValue): Integer;
begin
  Result:= -1;
  if pV is TJSONObject then
  begin
    var Ch: TJSONValue:= TJSONObject(pV).GetValue('changes');
    if Ch is TJSONObject then
    begin
      Result:= 0;
      for var P: TJSONPair in TJSONObject(Ch) do
        if P.JsonValue is TJSONArray then Inc(Result, TJSONArray(P.JsonValue).Count);
    end;
  end;
end;

function ErrMsg(pR: TT4fRpcResult; pId: Integer): string;
begin
  var E: TJSONObject:= pR.ErrorOf(pId);
  Result:= if (E <> nil) and (E.GetValue('message') <> nil) then E.GetValue('message').Value else '';
end;

procedure TDLT4fs5RenameOtherPathsTest.SetupFixture;
begin
  FRec:= TC4Rec.Create;
  var Fx: TC4Fx:= TC4Fx.Create('t4fs5-renoth');
  try
    var Work: string:= Fx.Work;
    var EngDir: string:= TPath.Combine(Work, 'eng');
    TDirectory.CreateDirectory(EngDir);
    var Eng: string:= TS4.Engine(EngDir, '');  // the lab manifest is written per lab; none until then
    var Run: TFunc<TArray<string>, string>:= function(pArgs: TArray<string>): string
      begin
        Result:= TDLProcess.Run(Eng, pArgs, Work).Both;
      end;
    var LibDir: string:= TPath.Combine(Work, 'libsrc');
    TDirectory.CreateDirectory(LibDir);
    TFile.Copy(TDLPaths.Repo('tests\fixtures\refactor\rename\libstub\LibStub.pas'), TPath.Combine(LibDir, 'LibStub.pas'));
    TDirectory.CreateDirectory(TPath.Combine(Work, 'libdb'));
    var Lib: string:= TT4fDb.Guard(TPath.Combine(Work, 'libdb\library-Win64.sqlite'));
    Run(['index', LibDir, '--db', Lib, '--library-db', 'none']);

    var NewLab: TFunc<string, string>:= function(pName: string): string
      begin
        var Root: string:= TPath.Combine(Work, pName);
        for var D: string in ['S', 'shared', 'A', 'B'] do TDirectory.CreateDirectory(TPath.Combine(Root, D));
        TFile.WriteAllText(TPath.Combine(Root, 'S\uShape.pas'), Lines(ShapeLines), TEncoding.ASCII);
        TFile.WriteAllText(TPath.Combine(Root, 'S\S.dpr'), Lines(['program S;', '', 'uses', '  uShape in ''uShape.pas'';', '', 'begin', 'end.']), TEncoding.ASCII);
        TFile.WriteAllText(TPath.Combine(Root, 'shared\uShared.pas'), Lines(['unit uShared;', '', 'interface', '', 'const', '  My_Const = 1;', '', 'implementation', '', 'end.']), TEncoding.ASCII);
        TFile.WriteAllText(TPath.Combine(Root, 'A\uA.pas'), Lines(['unit uA;', '', 'interface', '', 'uses', '  uShared;', '', 'function Get: Integer;', '', 'implementation', '',
          'function Get: Integer;', 'begin', '  Result:= My_Const;', 'end;', '', 'end.']), TEncoding.ASCII);
        TFile.WriteAllText(TPath.Combine(Root, 'B\uB.pas'), Lines(['unit uB;', '', 'interface', '', 'uses', '  uShared;', '', 'function Get: Integer;', '', 'implementation', '',
          'function Get: Integer;', 'begin', '  {$IFDEF NEVER_DEFINED}', '  Result:= My_Const + 1;', '  {$ELSE}', '  Result:= My_Const;', '  {$ENDIF}', 'end;', '', 'end.']), TEncoding.ASCII);
        for var P: string in ['A', 'B'] do
          TFile.WriteAllText(TPath.Combine(Root, P + '\' + P + '.dpr'), Lines(['program ' + P + ';', '', 'uses', '  uShared in ''..\shared\uShared.pas'',', '  u' + P + ' in ''u' + P + '.pas'';',
            '', 'begin', 'end.']), TEncoding.ASCII);
        var J: string:= TS4.JPath(Root);
        TFile.WriteAllText(TPath.Combine(EngDir, 'drag-lint.json'), '{ "settings": { "defaultPlatform": "Win64" }, "indexes": { "outDir": "' + TS4.JPath(TPath.Combine(Work, 'libdb')) + '", "sections": [' + #13#10 +
          '  { "name": "S", "include": ["' + J + '\\S\\S.dpr"], "db": "' + J + '\\S.sqlite" },' + #13#10 +
          '  { "name": "A", "include": ["' + J + '\\A\\A.dpr"], "db": "' + J + '\\A.sqlite" },' + #13#10 +
          '  { "name": "B", "include": ["' + J + '\\B\\B.dpr"], "db": "' + J + '\\B.sqlite" }' + #13#10 + ']}}' + #13#10, TEncoding.ASCII);
        TFile.WriteAllText(TPath.Combine(Root, 'cfg.json'), '{ "naming": { "field_prefix": "F", "param_prefix": "p", "const_case": ["PascalCase"] } }' + #13#10, TEncoding.ASCII);
        for var P: string in ['S', 'A', 'B'] do
          Run(['index', '--project', TPath.Combine(Root, P + '\' + P + '.dpr'), '--db', TT4fDb.Guard(TPath.Combine(Root, P + '.sqlite')), '--library-db', 'none']);
        Result:= Root;
      end;

    // LSP
    var R0: string:= NewLab('lsp');
    var Q: string:= Run(['query', '--name', 'Width', '--db', TT4fDb.Guard(TPath.Combine(R0, 'S.sqlite'))]);
    FRec.Add('F1 fixture indexed', Rx(Q, 'Width'), Q);
    var Before: string:= Txt(TPath.Combine(R0, 'S\uShape.pas'));
    var ShapeFile: string:= TPath.Combine(R0, 'S\uShape.pas');
    var Uri: string:= TS4.Uri(ShapeFile);
    var Src: TArray<string>:= TFile.ReadAllLines(ShapeFile);
    var Rename: TFunc<string, string, string, TT4fLspReq>:= function(pAt, pWord, pTo: string): TT4fLspReq
      begin
        var Ln: Integer:= 0;
        for var I: Integer:= 0 to High(Src) do
          if TRegEx.IsMatch(Src[I], pAt) then
          begin
            Ln:= I;
            Break;
          end;
        var Col: Integer:= TRegEx.Match(Src[Ln], '\b' + pWord + '\b').Index;
        Result:= TT4fLspReq.Req('textDocument/rename', '{"textDocument":{"uri":"' + Uri + '"},"position":{"line":' + IntToStr(Ln) + ',"character":' + IntToStr(Col) +
          '},"newName":"' + pTo + '"}');
      end;
    var Sess: TT4fRpcResult:= TT4fRpc.LspSession(Eng, Work, TPath.Combine(R0, 'S.sqlite'),
      [Rename('^\s*Width: Integer', 'Width', 'Breadth'), Rename('^\s*Height: Integer', 'Height', 'Tall'),
       Rename('^\s*Height: Integer', 'Height', 'ClassName'), Rename('^\s*Width: Integer', 'Width', 'WIDTH')], ['--db', Lib]);
    try
      FRec.Add('L1 Width -> Breadth is refused, naming [no-ref-occurrence] (a token in an inactive branch)', Rx(ErrMsg(Sess, 11), 'no-ref-occurrence'), 'err=' + ErrMsg(Sess, 11));
      FRec.Add('L2 control: Height -> Tall answers its proved edits (decl + the one read)', (Sess.ResultOf(12) <> nil) and (EditCount(Sess.ResultOf(12)) = 2), 'err=' + ErrMsg(Sess, 12));  // dl:ok magic-literal@0252 -- REVIEWED 2026-12-08 TB: JSON-RPC request id and edit count copied from the runner check
      FRec.Add('L3 Height -> ClassName is refused, naming [new-name-in-library]', Rx(ErrMsg(Sess, 13), 'new-name-in-library'), 'err=' + ErrMsg(Sess, 13));
      FRec.Add('L4 case-only Width -> WIDTH is no refusal: it cannot change a binding', (Sess.ResultOf(14) <> nil) and (EditCount(Sess.ResultOf(14)) >= 2), 'err=' + ErrMsg(Sess, 14));
    finally
      Sess.Free;
    end;
    FRec.Add('L6 the server wrote nothing', SameStr(Txt(ShapeFile), Before));

    // lint --fix, single project
    var R1: string:= NewLab('fieldfix');
    var O: string:= Run(['lint-all', '--db', TT4fDb.Guard(TPath.Combine(R1, 'S.sqlite')), '--config', TPath.Combine(R1, 'cfg.json'), '--library-db', Lib, '--rule', 'field-name-prefix',
      '--fix', '--apply', '--no-compile-gate', '--quiet']);
    var T: string:= Txt(TPath.Combine(R1, 'S\uShape.pas'));
    FRec.Add('N1 Width is left whole: the declaration and both reads keep the old name', RxC(T, '    Width: Integer;') and RxC(T, 'Result:= Width \+ 1;') and RxC(T, 'Result:= Width;'), T);
    FRec.Add('N2 the run names why: skipped (not-proved), [no-ref-occurrence]', Rx(O, 'not-proved') and Rx(O, 'no-ref-occurrence'), O);
    FRec.Add('N3 control: Height -> FHeight everywhere in the same run', RxC(T, '    FHeight: Integer;') and RxC(T, 'Result:= FHeight;') and not RxC(T, '\bHeight\b'), T);

    var R2: string:= NewLab('paramfix');
    O:= Run(['lint-all', '--db', TT4fDb.Guard(TPath.Combine(R2, 'S.sqlite')), '--config', TPath.Combine(R2, 'cfg.json'), '--library-db', Lib, '--rule', 'param-name-prefix',
      '--fix', '--apply', '--no-compile-gate', '--quiet']);
    T:= Txt(TPath.Combine(R2, 'S\uShape.pas'));
    FRec.Add('N4 xv -> pXv is refused: the routine reads the global pXv, and it would compile', RxC(T, 'Result:= xv \+ pXv;') and RxC(T, 'UseCapture\(xv: Integer\)'), T);
    FRec.Add('N5 the run names [capture-local]', Rx(O, 'capture-local'), O);
    FRec.Add('N6 control: yv -> pYv in header, body and interface', RxC(T, 'Result:= pYv;') and (TRegEx.Matches(T, 'UseClean\(pYv: Integer\)').Count = 2), T);

    var R3: string:= NewLab('casefix');
    O:= Run(['lint-all', '--db', TT4fDb.Guard(TPath.Combine(R3, 'S.sqlite')), '--config', TPath.Combine(R3, 'cfg.json'), '--library-db', Lib, '--rule', 'method-pascalcase',
      '--fix', '--apply', '--no-compile-gate', '--quiet']);
    T:= Txt(TPath.Combine(R3, 'S\uShape.pas'));
    FRec.Add('N7 doIt -> DoIt is written over the inactive-branch token: case only, nothing to prove', RxC(T, 'procedure DoIt;') and RxC(T, 'procedure TShape\.DoIt;'), O);

    var R4: string:= NewLab('fixline');
    var H: string:= Txt(TPath.Combine(R4, 'S\uShape.pas'));
    O:= Run(['lint', '--file', TPath.Combine(R4, 'S\uShape.pas'), '--db', TT4fDb.Guard(TPath.Combine(R4, 'S.sqlite')), '--config', TPath.Combine(R4, 'cfg.json'), '--library-db', Lib,
      '--fix', '--fix-line', '8', '--fix-rule', 'field-name-prefix', '--apply', '--no-compile-gate']);
    FRec.Add('N8 --fix-line (the IDE''s single fix): refused with the reason, nothing written',
      Rx(O, 'autofix: rename refused') and Rx(O, 'no-ref-occurrence') and SameStr(Txt(TPath.Combine(R4, 'S\uShape.pas')), H), O);

    // lint --fix, a unit two projects own
    var R5: string:= NewLab('owners');
    var Tri: TFunc<string>:= function: string
      begin
        Result:= Txt(TPath.Combine(R5, 'shared\uShared.pas')) + Txt(TPath.Combine(R5, 'A\uA.pas')) + Txt(TPath.Combine(R5, 'B\uB.pas'));
      end;
    var Hs: string:= Tri();
    var OwnerArgs: TArray<string>:= ['lint', '--file', TPath.Combine(R5, 'shared\uShared.pas'), '--db', TT4fDb.Guard(TPath.Combine(R5, 'A.sqlite')), '--config', TPath.Combine(R5, 'cfg.json'),
      '--library-db', Lib, '--rule', 'const-casing', '--fix', '--apply', '--no-compile-gate'];
    O:= Run(OwnerArgs);
    FRec.Add('M1 the token in B''s inactive branch drops the rename in every project', SameStr(Tri(), Hs), O);
    FRec.Add('M2 the plan names project B and [no-ref-occurrence]', Rx(O, 'dropped') and Rx(O, 'project B: .*no-ref-occurrence'), O);
    TFile.WriteAllText(TPath.Combine(R5, 'B\uB.pas'), Lines(['unit uB;', '', 'interface', '', 'uses', '  uShared;', '', 'function Get: Integer;', '', 'implementation', '',
      'function Get: Integer;', 'begin', '  Result:= My_Const;', 'end;', '', 'end.']), TEncoding.ASCII);
    O:= Run(OwnerArgs);
    T:= Tri();
    FRec.Add('M3 control: with B clean the rename lands in the unit and both projects', not RxC(T, 'My_Const') and (TRegEx.Matches(T, 'MyConst').Count = 3), O);
  finally
    Fx.Free;
  end;
end;

procedure TDLT4fs5RenameOtherPathsTest.TearDownFixture;
begin
  FRec.Free;
end;

procedure TDLT4fs5RenameOtherPathsTest.T1RenameOtherPathsLspCheck(const pId: string);
begin
  FRec.AssertCheck(pId);
end;

initialization
  TC4Registry.Add('T1RenameOtherPathsLspCheck', ['F1 fixture indexed', 'L1 Width -> Breadth is refused, naming [no-ref-occurrence] (a token in an inactive branch)',
    'L2 control: Height -> Tall answers its proved edits (decl + the one read)', 'L3 Height -> ClassName is refused, naming [new-name-in-library]',
    'L4 case-only Width -> WIDTH is no refusal: it cannot change a binding', 'L6 the server wrote nothing', 'N1 Width is left whole: the declaration and both reads keep the old name',
    'N2 the run names why: skipped (not-proved), [no-ref-occurrence]', 'N3 control: Height -> FHeight everywhere in the same run',
    'N4 xv -> pXv is refused: the routine reads the global pXv, and it would compile', 'N5 the run names [capture-local]', 'N6 control: yv -> pYv in header, body and interface',
    'N7 doIt -> DoIt is written over the inactive-branch token: case only, nothing to prove', 'N8 --fix-line (the IDE''s single fix): refused with the reason, nothing written',
    'M1 the token in B''s inactive branch drops the rename in every project', 'M2 the plan names project B and [no-ref-occurrence]',
    'M3 control: with B clean the rename lands in the unit and both projects']);
  TDUnitX.RegisterTestFixture(TDLT4fs5RenameOtherPathsTest);

end.
