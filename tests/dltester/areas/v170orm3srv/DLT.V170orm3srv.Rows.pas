unit DLT.V170orm3srv.Rows;

/// <summary>ORM3 SERVER LoopZero rows (INBOX-orm3-server-153, Lane C): case-magic-numbers is silent on the
/// labels of a `case X.ItemIndex of` / `case X.TabIndex of` (the labels are the control's item positions,
/// EWrkSLCT.pas:162); inline-on-large-routine measures the begin..end body, not the local type / var
/// declarations above it (MStreams.pas Memory2Int16, 23 lines of which 12 are body). Positive controls:
/// a case over a plain integer and over Items.Count still fires; a 23-line body and a try still fire.</summary>
/// <remarks>Fixtures areas\v170orm3srv\fixtures\uCaseIdx.txt and uInlineBody.txt; their lines are found by
/// their // K1 .. markers, never hard-coded. The engine runs in-process (TTwinKit.Lint). Category v170orm3srv.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T2c4.Common;

type
  /// <summary>case-magic-numbers ItemIndex selector and inline-on-large-routine body-length checks.</summary>
  [TestFixture]
  [Category('v170orm3srv')]
  TDLTV170orm3srvRowsTest = class
  strict private
    FRec: TC4Rec;
  public
    /// <summary>Lints both fixtures once and records every check.</summary>
    [SetupFixture] procedure SetupFixture;
    /// <summary>Frees the recorder.</summary>
    [TearDownFixture] procedure TearDownFixture;
    /// <summary>One test per recorded check.</summary>
    /// <param name="pId">Check id.</param>
    [Test]
    [TestCaseProvider('DLTC4Checks')]
    procedure RowsCheck(const pId: string);
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  System.Classes,
  DLT.Paths,
  DLT.TwinKit;

const
  CDir = 'tests\dltester\areas\v170orm3srv\fixtures\';
  CCaseRule = 'case-magic-numbers';
  CInlineRule = 'inline-on-large-routine';

/// <summary>The 1-based line of the fixture text that carries the marker pMarker.</summary>
function MarkerLine(const pText, pMarker: string): Integer;
begin
  Result:= 0;
  var L: TStringList:= TStringList.Create;
  try
    L.Text:= pText;
    for var I: Integer:= 0 to L.Count - 1 do
      if L[I].Contains(pMarker) then
        Exit(I + 1);
  finally
    L.Free;
  end;
end;

/// <summary>How many findings of rule pRule sit on the line.</summary>
function CountOn(const pAll: TArray<TTwinFind>; const pRule: string; pLine: Integer): Integer;
begin
  Result:= 0;
  for var F: TTwinFind in pAll do
    if (F.Rule = pRule) and (F.Line = pLine) then
      Inc(Result);
end;

procedure TDLTV170orm3srvRowsTest.SetupFixture;
begin
  FRec:= TC4Rec.Create;
  var Fx: TC4Fx:= TC4Fx.Create('v170orm3srv');
  try
    var CaseTxt: string:= TFile.ReadAllText(TDLPaths.Repo(CDir + 'uCaseIdx.txt'), TEncoding.ASCII);
    Fx.Put('uCaseIdx.pas', CaseTxt);
    var All: TArray<TTwinFind>:= TTwinKit.Lint(Fx, ['lint', Fx.P('uCaseIdx.pas'), '--rule', CCaseRule, '--enable', CCaseRule]);
    var Det: string:= 'case findings=' + IntToStr(Length(All));
    FRec.Add('K1 case X.ItemIndex label 0 is silent', CountOn(All, CCaseRule, MarkerLine(CaseTxt, '// K1')) = 0, Det);
    FRec.Add('K2 case X.ItemIndex label 1 is silent', CountOn(All, CCaseRule, MarkerLine(CaseTxt, '// K2')) = 0, Det);
    FRec.Add('K3 case X.TabIndex label is silent', CountOn(All, CCaseRule, MarkerLine(CaseTxt, '// K3')) = 0, Det);
    FRec.Add('KC1 control: case over an integer still fires', CountOn(All, CCaseRule, MarkerLine(CaseTxt, '// C1')) = 1, Det);
    FRec.Add('KC2 control: case over Items.Count still fires', CountOn(All, CCaseRule, MarkerLine(CaseTxt, '// C2')) = 1, Det);

    var InlTxt: string:= TFile.ReadAllText(TDLPaths.Repo(CDir + 'uInlineBody.txt'), TEncoding.ASCII);
    Fx.Put('uInlineBody.pas', InlTxt);
    All:= TTwinKit.Lint(Fx, ['lint', Fx.P('uInlineBody.pas'), '--rule', CInlineRule, '--enable', CInlineRule]);
    Det:= 'inline findings=' + IntToStr(Length(All));
    FRec.Add('I1 13-line body under 12 lines of local types is silent', CountOn(All, CInlineRule, MarkerLine(InlTxt, '// I1')) = 0, Det);
    FRec.Add('IC1 control: a 23-line body still fires', CountOn(All, CInlineRule, MarkerLine(InlTxt, '// C1')) = 1, Det);
    FRec.Add('IC2 control: a short body with try still fires', CountOn(All, CInlineRule, MarkerLine(InlTxt, '// C2')) = 1, Det);
  finally
    Fx.Free;
  end;
end;

procedure TDLTV170orm3srvRowsTest.TearDownFixture;
begin
  FRec.Free;
end;

procedure TDLTV170orm3srvRowsTest.RowsCheck(const pId: string);
begin
  FRec.AssertCheck(pId);
end;

initialization
  TC4Registry.Add('RowsCheck', ['K1 case X.ItemIndex label 0 is silent', 'K2 case X.ItemIndex label 1 is silent',
    'K3 case X.TabIndex label is silent', 'KC1 control: case over an integer still fires',
    'KC2 control: case over Items.Count still fires', 'I1 13-line body under 12 lines of local types is silent',
    'IC1 control: a 23-line body still fires', 'IC2 control: a short body with try still fires']);
  TDUnitX.RegisterTestFixture(TDLTV170orm3srvRowsTest);

end.