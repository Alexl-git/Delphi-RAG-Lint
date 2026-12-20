unit DLT.V171factspeed.FirstWrite;

/// <summary>1.71 FACTSPEED: what must not change when ISymbolStore.PutExtFacts writes a file's first
/// rows with a plain INSERT, and what TSymbolFactsScope keeps per file.</summary>
/// <remarks>New test (no PowerShell runner). Category v171factspeed. The alias tables' first write,
/// rewrite and batch borders are in DLT.V169store.AliasStore; this unit adds symbol_extras, the one
/// table whose key the producer can repeat.</remarks>

interface

uses
  DUnitX.TestFramework,
  DRagLint.Core.Interfaces,
  DRagLint.Core.Model,
  DRagLint.Storage.SQLite;

type
  /// <summary>First write and rewrite of symbol_extras; the form-file memo of TSymbolFactsScope.</summary>
  [TestFixture]
  [Category('v171factspeed')]
  TDLV171FactSpeedTest = class
  strict private
    FDir  : string;
    FObj  : TSQLiteSymbolStore;
    FStore: ISymbolStore;
    function Put(const pIdx, pParamIndex: TArray<Integer>): string;
  public
    /// <summary>A fresh migrated store per test.</summary>
    [Setup] procedure Setup;
    /// <summary>Releases the store and drops the work folder.</summary>
    [TearDown] procedure TearDown;
    /// <summary>E1: a first write lands one row per symbol (positive control).</summary>
    [Test] procedure E1_FirstWrite;
    /// <summary>E2: two rows for one symbol in a first write: the later one wins, nothing raises.</summary>
    [Test] procedure E2_RepeatedSymbolLaterWins;
    /// <summary>E3: a rewrite updates the changed row and drops the one not emitted again.</summary>
    [Test] procedure E3_RewriteUpdatesAndTrims;
    /// <summary>E4: string_exprs: every part lands on a first write, and a repeated (Ordinal, PartIndex)
    /// keeps the later text instead of raising.</summary>
    [Test] procedure E4_StringPartsRepeatLaterWins;
    /// <summary>D1: the bindings are read once: they outlive the form file's deletion.</summary>
    [Test] procedure D1_FormFileReadOnce;
    /// <summary>D2: "no form file" is remembered too, and another source file is asked afresh.</summary>
    [Test] procedure D2_MissingFormFileRemembered;
  end;

implementation

uses
  System.Generics.Collections,
  System.IOUtils,
  System.SysUtils,
  System.Variants,
  DLT.WorkDir,
  DRagLint.Doc.SymbolFacts;

const
  SYMBOLS_MAX = 2;
  PX_OLD_0 = 7; { param_index values, one per write and symbol }
  PX_OLD_1 = 8;
  PX_LATER = 9;
  PX_NEW = 5;
  DFM_TEXT = 'object frmOne: TfrmOne'#13#10'  OnCreate = FormCreate'#13#10'end'#13#10;

procedure TDLV171FactSpeedTest.Setup;
begin
  FDir  := TDLWorkDir.New('v171factspeed');
  FObj  := TSQLiteSymbolStore.Create(TPath.Combine(FDir, 'facts.sqlite'));
  FStore:= FObj;
  FStore.Migrate;
end;

procedure TDLV171FactSpeedTest.TearDown;
begin
  FObj  := nil;
  FStore:= nil;
  TDLWorkDir.Drop(FDir);
end;

{ One file transaction: two procedures P0 and P1, then one symbol_extras row per pIdx entry with the
  param_index beside it. Returns the stored rows as 'name:param_index|..', by symbol name. }
function TDLV171FactSpeedTest.Put(const pIdx, pParamIndex: TArray<Integer>): string;
var
  Tok: TFileTxToken;
  F  : TExtFileFacts;
  Ids: TDictionary<Integer, Int64>;
begin
  Ids:= TDictionary<Integer, Int64>.Create;
  try
    Tok:= FStore.OpenFileTx('v171extras.pas', 0, 'sha', 'delphi13');
    try
      for var I: Integer:= 0 to SYMBOLS_MAX - 1 do
      begin
        var S: TSymbol:= Default(TSymbol);
        S.Kind         := skProcedure;
        S.Name         := 'P' + IntToStr(I);
        S.QualifiedName:= 'v171extras.' + S.Name;
        S.ParentId     := -1;
        S.StartLine    := I + 1;
        S.EndLine      := I + 1;
        S.StartCol     := 1;
        S.EndCol       := SYMBOLS_MAX;
        Ids.Add(I, FStore.UpsertSymbol(Tok, S));
      end;
      F:= Default(TExtFileFacts);
      Assert.AreEqual(Length(pIdx), Length(pParamIndex), 'one param_index per row');
      for var I: Integer:= 0 to High(pIdx) do  // dl:ok index-possibly-out-of-range@fee2 -- REVIEWED 2026-12-20 FACTSPEED: equal lengths are asserted above
      begin
        var X: TSymbolExtraRow:= Default(TSymbolExtraRow);
        X.SymbolIdx := pIdx[I];
        X.ParamMode := 'var';
        X.ParamIndex:= pParamIndex[I];
        F.SymbolExtras:= F.SymbolExtras + [X];
      end;
      FStore.PutExtFacts(Tok, F, Ids);
      FStore.CommitFileTx(Tok);
    except
      FStore.RollbackFileTx(Tok);
      raise;
    end;
  finally
    Ids.Free;
  end;
  Result:= VarToStrDef(FObj.GetConnection.ExecSQLScalar(
    'SELECT group_concat(n || '':'' || p, ''|'') FROM (SELECT s.name AS n, x.param_index AS p FROM symbol_extras x ' +
    'JOIN symbols s ON s.id = x.symbol_id ORDER BY s.name)'), '');
end;

procedure TDLV171FactSpeedTest.E1_FirstWrite;
begin
  Assert.AreEqual('P0:7|P1:8', Put([0, 1], [PX_OLD_0, PX_OLD_1]));
end;

procedure TDLV171FactSpeedTest.E2_RepeatedSymbolLaterWins;
begin
  Assert.AreEqual('P0:9|P1:8', Put([0, 1, 0], [PX_OLD_0, PX_OLD_1, PX_LATER]));
end;

procedure TDLV171FactSpeedTest.E3_RewriteUpdatesAndTrims;
begin
  Put([0, 1], [PX_OLD_0, PX_OLD_1]);
  Assert.AreEqual('P1:5', Put([1], [PX_NEW]));
end;

procedure TDLV171FactSpeedTest.E4_StringPartsRepeatLaterWins;

  { Writes one file whose only expression has the given part texts at the given part indexes. }
  function PutParts(const pFile: string; const pTexts: TArray<string>; const pParts: TArray<Integer>): string;
  var
    Tok: TFileTxToken;
    F  : TExtFileFacts;
  begin
    Assert.AreEqual(Length(pTexts), Length(pParts), 'one index per text');
    Tok:= FStore.OpenFileTx(pFile, 0, 'sha', 'delphi13');
    try
      F:= Default(TExtFileFacts);
      for var I: Integer:= 0 to High(pTexts) do  // dl:ok index-possibly-out-of-range@0205 -- REVIEWED 2026-12-20 FACTSPEED: equal lengths are asserted above
      begin
        var S: TStringExprPartRow:= Default(TStringExprPartRow);
        S.PartIndex:= pParts[I];
        S.PartText := pTexts[I];
        S.PartKind := 'lit';
        S.Shape    := 'concat';
        F.StringExprs:= F.StringExprs + [S];
      end;
      FStore.PutExtFacts(Tok, F, nil);
      FStore.CommitFileTx(Tok);
    except
      FStore.RollbackFileTx(Tok);
      raise;
    end;
    Result:= VarToStrDef(FObj.GetConnection.ExecSQLScalar('SELECT group_concat(part_index || '':'' || part_text, ''|'') FROM ' +
      '(SELECT e.* FROM string_exprs e JOIN files f ON f.id = e.file_id WHERE f.path LIKE ''%' + pFile + ''' ORDER BY part_index)'), '');
  end;

begin
  Assert.AreEqual('0:a|1:b', PutParts('v171parts.pas', ['a', 'b'], [0, 1]), 'distinct parts');
  Assert.AreEqual('0:c|1:b', PutParts('v171repeat.pas', ['a', 'b', 'c'], [0, 1, 0]), 'the later part 0 wins');
end;

procedure TDLV171FactSpeedTest.D1_FormFileReadOnce;
var
  Scope : TSymbolFactsScope;
  Ids   : TDictionary<Integer, Int64>;
  Source: string;
  Root  : string;
begin
  Source:= TPath.Combine(FDir, 'uOne.pas');
  TFile.WriteAllText(TPath.ChangeExtension(Source, '.dfm'), DFM_TEXT, TEncoding.ASCII);
  Ids:= TDictionary<Integer, Int64>.Create;
  Scope:= TSymbolFactsScope.Create(nil, Ids);
  try
    Assert.IsNotNull(Scope.DfmEvents(Source, Root), 'form file found');
    Assert.AreEqual('frmOne.OnCreate', Scope.DfmEvents(Source, Root)['formcreate']);
    TFile.Delete(TPath.ChangeExtension(Source, '.dfm'));
    Assert.AreEqual('frmOne.OnCreate', Scope.DfmEvents(Source, Root)['formcreate'], 'answered from memory');
    Assert.AreEqual('tfrmone', LowerCase(Root));
  finally
    Scope.Free;
    Ids.Free;
  end;
end;

procedure TDLV171FactSpeedTest.D2_MissingFormFileRemembered;
var
  Scope: TSymbolFactsScope;
  Ids  : TDictionary<Integer, Int64>;
  Plain: string;
  Form : string;
  Root : string;
begin
  Plain:= TPath.Combine(FDir, 'uPlain.pas');
  Form := TPath.Combine(FDir, 'uForm.pas');
  Ids:= TDictionary<Integer, Int64>.Create;
  Scope:= TSymbolFactsScope.Create(nil, Ids);
  try
    Assert.IsNull(Scope.DfmEvents(Plain, Root), 'no form file');
    TFile.WriteAllText(TPath.ChangeExtension(Plain, '.dfm'), DFM_TEXT, TEncoding.ASCII);
    TFile.WriteAllText(TPath.ChangeExtension(Form, '.fmx'), DFM_TEXT, TEncoding.ASCII);
    Assert.IsNull(Scope.DfmEvents(Plain, Root), 'remembered');
    Assert.IsNotNull(Scope.DfmEvents(Form, Root), 'another file is asked, .fmx included');
  finally
    Scope.Free;
    Ids.Free;
  end;
end;

initialization
  TDUnitX.RegisterTestFixture(TDLV171FactSpeedTest);

end.
