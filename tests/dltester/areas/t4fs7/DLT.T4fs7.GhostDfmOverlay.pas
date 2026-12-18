unit DLT.T4fs7.GhostDfmOverlay;

/// <summary>Twin of run_ghost_dfm_overlay.ps1: the engine contract the plugin's ghost-DFM overlay relies on. `ghost-check --overlays` compiles unsaved editor buffers; a .dfm overlay ALONE reports nothing (the compiler does not cross-check the .pas field list against it), a .dfm overlay PLUS a .pas overlay with the field removed reports E2003 naming Edit1, and identity overlays are clean.</summary>
/// <remarks>Same 19 checks as the runner (1:1), in the runner's order. Case B is the firing control of case C (a compiler hint H2219 proves the compiler really ran on the fixture). After every case the real .pas / .dfm are byte- and FILETIME-exact and no file appeared under _D-RAG. Needs a working dcc64. The fixture is a scratch folder (TC4Fx); `ghost-check` runs with that folder as its working directory. Category t4fs7.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T2c4.Common;

type
  /// <summary>run_ghost_dfm_overlay.ps1 twin.</summary>
  [TestFixture]
  [Category('t4fs7')]
  TDLT4fs7GhostDfmOverlayTest = class
  strict private
    FRec: TC4Rec;
  public
    /// <summary>Runs the three cases once.</summary>
    [SetupFixture] procedure SetupFixture;
    /// <summary>Frees the recorder.</summary>
    [TearDownFixture] procedure TearDownFixture;
    /// <summary>One test per Check of the runner.</summary>
    /// <param name="pId">Check id.</param>
    [Test]
    [TestCaseProvider('DLTC4Checks')]
    procedure T1GhostDfmOverlayCheck(const pId: string);
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  System.JSON,
  System.Hash,
  System.Generics.Collections,
  System.RegularExpressions,
  Winapi.Windows,
  DLT.Process,
  DLT.T3s1.Common;

const
  GdPas = 'unit uForm;'#13#10#13#10'interface'#13#10#13#10'uses'#13#10'  System.Classes, Vcl.Forms, Vcl.StdCtrls;'#13#10#13#10'type'#13#10 +
    '  TForm1 = class(TForm)'#13#10'    Edit1: TEdit;'#13#10'  private'#13#10'    function ReadIt: string;'#13#10'  end;'#13#10#13#10 +
    'var'#13#10'  Form1: TForm1;'#13#10#13#10'implementation'#13#10#13#10'{$R *.dfm}'#13#10#13#10'function TForm1.ReadIt: string;'#13#10 +
    'begin'#13#10'  Result := Edit1.Text;'#13#10'end;'#13#10#13#10'end.'#13#10;
  GdDfm = 'object Form1: TForm1'#13#10'  Left = 0'#13#10'  Top = 0'#13#10'  Caption = ''Form1'''#13#10'  ClientHeight = 100'#13#10 +
    '  ClientWidth = 200'#13#10'  object Edit1: TEdit'#13#10'    Left = 8'#13#10'    Top = 8'#13#10'    Width = 121'#13#10 +
    '    Height = 21'#13#10'    TabOrder = 0'#13#10'  end'#13#10'end'#13#10;
  GdDpr = 'program GhostF;'#13#10#13#10'uses'#13#10'  Vcl.Forms,'#13#10'  uForm in ''uForm.pas'' {Form1};'#13#10#13#10'{$R *.res}'#13#10#13#10 +
    'begin'#13#10'  Application.Initialize;'#13#10'  Application.CreateForm(TForm1, Form1);'#13#10'  Application.Run;'#13#10'end.'#13#10;
  GdDproj = '<Project xmlns="http://schemas.microsoft.com/developer/msbuild/2003">'#13#10 +
    '  <PropertyGroup><MainSource>GhostF.dpr</MainSource><DCC_DcuOutput>.\$(Platform)\$(Config)\DCU</DCC_DcuOutput></PropertyGroup>'#13#10 +
    '  <ItemGroup><DCCReference Include="uForm.pas"><Form>Form1</Form></DCCReference></ItemGroup>'#13#10'</Project>'#13#10;

  GdHighWordBits = 32;  // a FILETIME is two DWORDs: high word shifted up by 32 bits

type
  TGdStamp = record
    Sha: string;
    Ft: Int64;
  end;

  TGdCase = record
    Items: TArray<TJSONObject>;
    Raw: string;
  end;

function GdStamp(const pPath: string): TGdStamp;
begin
  Result.Sha:= THashSHA2.GetHashStringFromFile(pPath);
  Result.Ft:= 0;
  var H: THandle:= CreateFile(PChar(pPath), GENERIC_READ, FILE_SHARE_READ or FILE_SHARE_WRITE, nil, OPEN_EXISTING, FILE_ATTRIBUTE_NORMAL, 0);
  if H = INVALID_HANDLE_VALUE then
    Exit;
  try
    var Ft: TFileTime;
    if GetFileTime(H, nil, nil, @Ft) then
      Result.Ft:= (Int64(Ft.dwHighDateTime) shl GdHighWordBits) or Ft.dwLowDateTime;
  finally
    CloseHandle(H);
  end;
end;

function GdText(const pValue: TJSONObject; const pKey: string): string;
begin
  Result:= '';
  if pValue.GetValue(pKey) <> nil then
    Result:= pValue.GetValue(pKey).Value;
end;

function GdSelect(const pItems: TArray<TJSONObject>; pErrorsOnly: Boolean): TArray<TJSONObject>;
begin
  Result:= nil;
  for var O in pItems do
    if (not pErrorsOnly) or (GdText(O, 'severity') = 'Error') then
      Result:= Result + [O];
end;

/// <summary>Runs `ghost-check` with the overlay manifest; the JSON array is cut between the first '[' and the last ']' of stdout as the runner does. Items are owned by pKeep.</summary>
function GdRun(pFx: TC4Fx; pKeep: TObjectList<TJSONValue>; const pTag: string; const pPairs: array of string): TGdCase;
begin
  var Lines: string:= '';
  for var Pair in pPairs do
    Lines:= Lines + Pair + #13#10;
  pFx.Put(pTag + '.txt', Lines);
  var R: TDLProcResult:= TT3.Go(pFx, ['ghost-check', pFx.P('GhostF.dproj'), '--overlays', pFx.P(pTag + '.txt'), '--platform', 'win64', '--format', 'json']);
  Result.Raw:= R.StdOut;
  Result.Items:= nil;
  var First: Integer:= Pos('[', R.StdOut);
  var Last: Integer:= R.StdOut.LastIndexOf(']') + 1;
  if (First = 0) or (Last < First) then
    Exit;
  var Arr: TJSONValue:= TJSONObject.ParseJSONValue(Copy(R.StdOut, First, Last - First + 1));
  if Arr = nil then
    Exit;
  pKeep.Add(Arr);
  if Arr is not TJSONArray then
    Exit;
  var List: TList<TJSONObject>:= TList<TJSONObject>.Create;
  try
    for var Cur: TJSONValue in TJSONArray(Arr) do
      if Cur is TJSONObject then
        List.Add(TJSONObject(Cur));
    Result.Items:= List.ToArray;
  finally
    List.Free;
  end;
end;

/// <summary>The four D checks of a case: real .pas / .dfm byte- and FILETIME-exact against the stamps taken before the first case, no _D-RAG folder and no file under it.</summary>
procedure GdUntouched(pRec: TC4Rec; pFx: TC4Fx; const pTag: string; const pS0Pas, pS0Dfm: TGdStamp);
begin
  var P: TGdStamp:= GdStamp(pFx.P('uForm.pas'));
  var D: TGdStamp:= GdStamp(pFx.P('uForm.dfm'));
  pRec.Add(pTag + ' D: real .pas byte- and FILETIME-exact', (P.Sha = pS0Pas.Sha) and (P.Ft = pS0Pas.Ft));
  pRec.Add(pTag + ' D: real .dfm byte- and FILETIME-exact', (D.Sha = pS0Dfm.Sha) and (D.Ft = pS0Dfm.Ft));
  pRec.Add(pTag + ' D0: no _D-RAG folder appeared beside the project', not TDirectory.Exists(pFx.P('_D-RAG')));
  var Files: Integer:= 0;
  if TDirectory.Exists(pFx.P('_D-RAG')) then
    Files:= Length(TDirectory.GetFiles(pFx.P('_D-RAG'), '*', TSearchOption.soAllDirectories));
  pRec.Add(pTag + ' D: no file appeared under _D-RAG (an empty dir is tolerated)', Files = 0);
end;

procedure TDLT4fs7GhostDfmOverlayTest.SetupFixture;
begin
  FRec:= TC4Rec.Create;
  var Keep: TObjectList<TJSONValue>:= TObjectList<TJSONValue>.Create(True);
  var Fx: TC4Fx:= TC4Fx.Create('t4fs7-ghostdfm');
  try
    Fx.Put('GhostF.dpr', GdDpr);
    Fx.Put('uForm.pas', GdPas);
    Fx.Put('uForm.dfm', GdDfm);
    Fx.Put('GhostF.dproj', GdDproj);
    var OvDfm: string:= TRegEx.Replace(GdDfm, '  object Edit1.*?  end'#13#10, '', [roSingleLine]);
    var OvPas: string:= StringReplace(GdPas, '    Edit1: TEdit;'#13#10, '', []);
    Fx.Put('dfm-only.dfm', OvDfm);
    Fx.Put('pas-deleted.pas', OvPas);
    FRec.Add('overlay dfm-only really lacks Edit1', not Fx.Text('dfm-only.dfm').Contains('Edit1'));
    FRec.Add('overlay pas-deleted really lacks the field but still reads Edit1.Text',
      (not Fx.Text('pas-deleted.pas').Contains('Edit1: TEdit')) and Fx.Text('pas-deleted.pas').Contains('Edit1.Text'));
    var RealPas: string:= Fx.P('uForm.pas');
    var RealDfm: string:= Fx.P('uForm.dfm');
    var S0Pas: TGdStamp:= GdStamp(RealPas);
    var S0Dfm: TGdStamp:= GdStamp(RealDfm);

    // CASE A -- .dfm overlay ALONE: NO error (caveat pinned)
    var Ra: TGdCase:= GdRun(Fx, Keep, 'A', [RealDfm + #9 + Fx.P('dfm-only.dfm')]);
    FRec.Add('A: no Error reported (if one appears the contract changed: update the plugin plan)', Length(GdSelect(Ra.Items, True)) = 0, Ra.Raw);
    GdUntouched(FRec, Fx, 'A', S0Pas, S0Dfm);

    // CASE B -- .dfm + .pas overlays: E2003 naming Edit1 (FIRING control)
    var Rb: TGdCase:= GdRun(Fx, Keep, 'B', [RealDfm + #9 + Fx.P('dfm-only.dfm'), RealPas + #9 + Fx.P('pas-deleted.pas')]);
    var Hits: TArray<TJSONObject>:= nil;
    for var O in GdSelect(Rb.Items, True) do
      if (GdText(O, 'code') = 'E2003') and GdText(O, 'message').Contains('Edit1') then
        Hits:= Hits + [O];
    FRec.Add('B: an E2003 Undeclared identifier naming Edit1 is reported', Length(Hits) >= 1, Rb.Raw);
    FRec.Add('B: it is located in uForm.pas', (Length(Hits) >= 1) and TRegEx.IsMatch(GdText(Hits[0], 'file'), 'uForm\.pas$', [roIgnoreCase]));
    var Hints: Integer:= 0;
    for var O in Rb.Items do
      if TRegEx.IsMatch(GdText(O, 'code'), '^H', [roIgnoreCase]) then
        Inc(Hints);
    FRec.Add('B: the compiler really ran on this fixture (a compiler hint is also present)', Hints >= 1, 'proves C below is not vacuous');
    GdUntouched(FRec, Fx, 'B', S0Pas, S0Dfm);

    // CASE C -- unmodified .dfm + .pas as overlays: clean (silence pair for B)
    var Rc: TGdCase:= GdRun(Fx, Keep, 'C', [RealDfm + #9 + RealDfm, RealPas + #9 + RealPas]);
    FRec.Add('C: no Error reported', Length(GdSelect(Rc.Items, True)) = 0, Rc.Raw);
    GdUntouched(FRec, Fx, 'C', S0Pas, S0Dfm);
  finally
    Fx.Free;
    Keep.Free;
  end;
end;

procedure TDLT4fs7GhostDfmOverlayTest.TearDownFixture;
begin
  FRec.Free;
end;

procedure TDLT4fs7GhostDfmOverlayTest.T1GhostDfmOverlayCheck(const pId: string);
begin
  FRec.AssertCheck(pId);
end;

initialization
  TC4Registry.Add('T1GhostDfmOverlayCheck', ['overlay dfm-only really lacks Edit1',
    'overlay pas-deleted really lacks the field but still reads Edit1.Text',
    'A: no Error reported (if one appears the contract changed: update the plugin plan)',
    'A D: real .pas byte- and FILETIME-exact',
    'A D: real .dfm byte- and FILETIME-exact',
    'A D0: no _D-RAG folder appeared beside the project',
    'A D: no file appeared under _D-RAG (an empty dir is tolerated)',
    'B: an E2003 Undeclared identifier naming Edit1 is reported',
    'B: it is located in uForm.pas',
    'B: the compiler really ran on this fixture (a compiler hint is also present)',
    'B D: real .pas byte- and FILETIME-exact',
    'B D: real .dfm byte- and FILETIME-exact',
    'B D0: no _D-RAG folder appeared beside the project',
    'B D: no file appeared under _D-RAG (an empty dir is tolerated)',
    'C: no Error reported',
    'C D: real .pas byte- and FILETIME-exact',
    'C D: real .dfm byte- and FILETIME-exact',
    'C D0: no _D-RAG folder appeared beside the project',
    'C D: no file appeared under _D-RAG (an empty dir is tolerated)']);
  TDUnitX.RegisterTestFixture(TDLT4fs7GhostDfmOverlayTest);

end.
