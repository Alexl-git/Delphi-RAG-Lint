unit DLT.T4e8.RenameRecpath;

/// <summary>Twin of run_rename_recpath.ps1 (RF 150): a record-constant field path that walks off the project into a library
/// record and through an array level (CWrap: TWrap = (Sh: (Pts: ((X: 1; Y: 2))))) is decided, not refused, when the field X
/// of the project's TMine is renamed; the same shape off a type no index holds stays refused [receiver-untyped]. PLAN-ONLY
/// against a miniature stub library (tests\fixtures\refactor\rename_recpath\libsrc).</summary>
/// <remarks>The runner needs rsvars.bat only for its SKIP line; it compiles nothing. The twin keeps that SKIP (TT4eDcc.Available).
/// Engine on the process route (TT4e8Fx). The runner's 5 checks -> 5 tests. Category t4e8.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T2c4.Common;

type
  /// <summary>run_rename_recpath.ps1 twin.</summary>
  [TestFixture]
  [Category('t4e8')]
  TDLT4e8RenameRecpathTest = class
  strict private
    FRec: TC4Rec;
    FSkip: string;
  public
    /// <summary>Indexes the stub library and the lab once, plans the rename and records every check.</summary>
    [SetupFixture] procedure SetupFixture;
    /// <summary>Frees the recorder.</summary>
    [TearDownFixture] procedure TearDownFixture;
    /// <summary>One test per check of the runner.</summary>
    /// <param name="pId">Check id.</param>
    [Test]
    [TestCaseProvider('DLTC4Checks')]
    procedure TT4e8RenameRecpathCheck(const pId: string);
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  System.JSON,
  System.RegularExpressions,
  DLT.Paths,
  DLT.T4e.Dcc,
  DLT.T4e8.Common;

const
  C_PLAN = 'plan ran (JSON)';
  C_C1 = 'c1 the library-walk sites (CWrap X x2) are decided, not refused';
  C_P1 = 'p1 the project field itself is edited (decl + CMine)';
  C_P2 = 'p2 the same path off an unknown type stays refused [receiver-untyped]';
  C_P2B = 'p2 nothing else is refused';
  MIN_EDITS = 2;

function Ids: TArray<string>;
begin
  Result:= [C_PLAN, C_C1, C_P1, C_P2, C_P2B];
end;

function Arr(pJ: TJSONValue; const pName: string): TJSONArray;
begin
  Result:= nil;
  if pJ is TJSONObject then
    Result:= TJSONObject(pJ).GetValue(pName) as TJSONArray;
end;

function CountWhy(pRefusals: TJSONArray; const pRx: string; out pFirstKind: string): Integer;
begin
  Result:= 0;
  pFirstKind:= '';
  if pRefusals = nil then
    Exit;
  for var E: TJSONValue in pRefusals do
    if TRegEx.IsMatch(E.GetValue<string>('why', ''), pRx) then
    begin
      if Result = 0 then
        pFirstKind:= E.GetValue<string>('kind', '');
      Inc(Result);
    end;
end;

procedure TDLT4e8RenameRecpathTest.SetupFixture;
begin
  FRec:= TC4Rec.Create;
  FSkip:= '';
  if not TT4eDcc.Available then
  begin
    FSkip:= 'SKIP: no rsvars.bat';
    Exit;
  end;
  var Fx: TT4e8Fx:= TT4e8Fx.Create('t4e8recpath');
  try
    try
      var Src: string:= TDLPaths.Repo('tests\fixtures\refactor\rename_recpath');
      var LibDir: string:= Fx.P('libsrc');
      TDirectory.CreateDirectory(LibDir);
      for var F: string in TDirectory.GetFiles(TPath.Combine(Src, 'libsrc'), '*.pas') do
        TFile.Copy(F, TPath.Combine(LibDir, TPath.GetFileName(F)), True);
      var Lib: string:= Fx.P('lib.sqlite');
      Fx.Run(['index', LibDir, '--db', Lib, '--library-db', 'none']);
      var Root: string:= Fx.P('rp');
      TDirectory.CreateDirectory(Root);
      for var Ext: string in ['*.pas', '*.dpr', '*.dproj'] do
        for var F: string in TDirectory.GetFiles(Src, Ext) do
          TFile.Copy(F, TPath.Combine(Root, TPath.GetFileName(F)), True);
      var Db: string:= Fx.P('rp.sqlite');
      Fx.IndexProj(TPath.Combine(Root, 'RpRen.dproj'), Db, ['--library-db', Lib]);
      Fx.OutOnly:= True;
      var Pl: TC4Res:= Fx.Run(['rename', '--kind', 'symbol', '--name', 'RpTypes.TMine.X', '--to', 'Xx', '--db', Db, '--library-db', Lib,
        '--plan', '--json']);
      var Refusals: TJSONArray:= Arr(Pl.J, 'refusals');
      var Kind, Dummy: string;
      var Cw: Integer:= CountWhy(Refusals, '"TWrap\.', Dummy);
      var Cg: Integer:= CountWhy(Refusals, '"TGhostWrap\.', Kind);
      var Total: Integer:= (if Refusals = nil then 1 else Refusals.Count);  // as the runner: @($null.refusals).Count is 1 in PowerShell, so a plan without a refusals array (the stub engine) fails 'nothing else is refused'
      var Edits: TJSONArray:= Arr(Pl.J, 'edits');
      var EditCount: Integer:= (if Edits = nil then 0 else Edits.Count);
      FRec.Add(C_PLAN, (Pl.Code = 0) and (Pl.J <> nil), Pl.Out);
      FRec.Add(C_C1, Cw = 0, 'refusals on TWrap: ' + Cw.ToString);
      FRec.Add(C_P1, EditCount >= MIN_EDITS, 'edits=' + EditCount.ToString);
      FRec.Add(C_P2, (Cg >= 1) and (Kind = 'receiver-untyped'), 'TGhostWrap refusals=' + Cg.ToString + ' kind=' + Kind);
      FRec.Add(C_P2B, Total = Cg, Pl.Out);
    except
      on E: Exception do
        TT4e8.NotReached(FRec, Ids, FRec.Count, E.ClassName + ': ' + E.Message);
    end;
  finally
    Fx.Free;
  end;
end;

procedure TDLT4e8RenameRecpathTest.TearDownFixture;
begin
  FRec.Free;
end;

procedure TDLT4e8RenameRecpathTest.TT4e8RenameRecpathCheck(const pId: string);
begin
  if FSkip <> '' then
    Assert.Pass(FSkip);
  FRec.AssertCheck(pId);
end;

initialization
  TC4Registry.Add('TT4e8RenameRecpathCheck', Ids);
  TDUnitX.RegisterTestFixture(TDLT4e8RenameRecpathTest);

end.
