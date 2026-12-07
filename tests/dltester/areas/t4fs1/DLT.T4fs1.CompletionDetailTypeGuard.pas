unit DLT.T4fs1.CompletionDetailTypeGuard;

/// <summary>Twin of run_completion_detail_type_guard.ps1: a completion item's `detail` must carry the symbol's TYPE and never its qualified name. One class (private / public field, read-write / read-only property, function, parameterless procedure) is completed after `T.`; DoIt must not report `.DoIt`; the five type controls and the [private] / [read-only] qualifiers must survive.</summary>
/// <remarks>Same 11 checks as the runner (1:1: index built, probe located, answered, the defect, five controls, two qualifiers). LSP: TT4fRpc.LspSession on a scratch DB (initialize, initialized, textDocument/completion, shutdown; the runner used ids 1 / 2 / 3, here 1 / 11 / 2: the id is not asserted). Spawned engine, stdin from a file. Category t4fs1.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T2c4.Common;

type
  /// <summary>run_completion_detail_type_guard.ps1 twin.</summary>
  [TestFixture]
  [Category('t4fs1')]
  TDLT4fs1CompletionDetailTypeGuardTest = class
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
    procedure T1DetailCheck(const pId: string);
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  System.JSON,
  System.RegularExpressions,
  DLT.T4f.Common,
  DLT.T4fs1.Common;

const
  Src =
    'unit uDetail;'#10'interface'#10'type'#10'  TThing = class'#10'  private'#10'    FCount: Integer;'#10'  public'#10'    FName    : string;'#10 +
    '    procedure DoIt;'#10'    function  Total(const A: Integer): Int64;'#10'    property  Count: Integer read FCount write FCount;'#10 +
    '    property  Caption: string read FName;'#10'  end;'#10'procedure Go;'#10'implementation'#10'procedure TThing.DoIt; begin end;'#10 +
    'function TThing.Total(const A: Integer): Int64; begin Result := A; end;'#10'procedure Go;'#10'var'#10'  T: TThing;'#10'begin'#10 +
    '  T := TThing.Create;'#10'  T.DoIt;'#10'end;'#10'end.'#10;

procedure TDLT4fs1CompletionDetailTypeGuardTest.SetupFixture;
begin
  FRec:= TC4Rec.Create;
  var Fx: TC4Fx:= TC4Fx.Create('t4fs1-cdt');
  try
    Fx.Put('src\uDetail.pas', Src);
    FRec.Add('built the fixture index', (TT4s1.Idx(Fx, Fx.P('src'), '') = 0) and TFile.Exists(Fx.Db));
    var Ln: Integer:= TT4s1.LineOf(Src, 'T.DoIt;') - 1;
    FRec.Add('located the member-access probe', Ln >= 0, 'line0=' + IntToStr(Ln));
    var Col: Integer:= Src.Replace(#10, #13#10).Split([#13#10])[Ln].IndexOf('.') + 1;
    var R: TT4fRpcResult:= TT4s1.Lsp(Fx, [TT4fLspReq.Req('textDocument/completion',
      TT4fRpc.PosParams(TT4fRpc.FileUri(Fx.P('src\uDetail.pas')), Ln, Col))]);
    try
      var Items: TJSONArray:= TT4s1.ItemsOf(R, T4F_LSP_ID_FIRST);

      var Cnt: Integer:= (if Items = nil then 0 else Items.Count);
      FRec.Add('the member completion answered', Cnt > 0, 'count=' + IntToStr(Cnt));
      var DoIt: string:= TT4s1.DetailIn(Items, 'DoIt');
      FRec.Add('a parameterless procedure does not report its own qualified name', not TRegEx.IsMatch(DoIt, '\.DoIt'), 'detail=''' + DoIt + '''');
      FRec.Add('CONTROL: FCount (private field) reports its type', TT4s1.DetailIn(Items, 'FCount').Contains('Integer'), TT4s1.DetailIn(Items, 'FCount'));
      FRec.Add('CONTROL: FName (public field) reports its type', TT4s1.DetailIn(Items, 'FName').Contains('string'), TT4s1.DetailIn(Items, 'FName'));
      FRec.Add('CONTROL: Count (read/write property) reports its type', TT4s1.DetailIn(Items, 'Count').Contains('Integer'), TT4s1.DetailIn(Items, 'Count'));
      FRec.Add('CONTROL: Caption (read-only property) reports its type', TT4s1.DetailIn(Items, 'Caption').Contains('string'), TT4s1.DetailIn(Items, 'Caption'));
      FRec.Add('CONTROL: Total (function return) reports its type', TT4s1.DetailIn(Items, 'Total').Contains('Int64'), TT4s1.DetailIn(Items, 'Total'));
      FRec.Add('CONTROL: the [private] qualifier survives', TT4s1.DetailIn(Items, 'FCount').Contains('[private]'), TT4s1.DetailIn(Items, 'FCount'));
      FRec.Add('CONTROL: the [read-only] qualifier survives', TT4s1.DetailIn(Items, 'Caption').Contains('[read-only]'), TT4s1.DetailIn(Items, 'Caption'));
    finally
      R.Free;
    end;
  finally
    Fx.Free;
  end;
end;

procedure TDLT4fs1CompletionDetailTypeGuardTest.TearDownFixture;
begin
  FRec.Free;
end;

procedure TDLT4fs1CompletionDetailTypeGuardTest.T1DetailCheck(const pId: string);
begin
  FRec.AssertCheck(pId);
end;

initialization
  TC4Registry.Add('T1DetailCheck', ['built the fixture index', 'located the member-access probe', 'the member completion answered',
    'a parameterless procedure does not report its own qualified name', 'CONTROL: FCount (private field) reports its type',
    'CONTROL: FName (public field) reports its type', 'CONTROL: Count (read/write property) reports its type',
    'CONTROL: Caption (read-only property) reports its type', 'CONTROL: Total (function return) reports its type',
    'CONTROL: the [private] qualifier survives', 'CONTROL: the [read-only] qualifier survives']);
  TDUnitX.RegisterTestFixture(TDLT4fs1CompletionDetailTypeGuardTest);

end.
