unit DLT.V170blibspeed2.SymbolSql;

/// <summary>1.70 LIBSPEED2: the Symbol Search SQL (DragLint.Plugin.SymbolRow.BuildSymbolSql) answers the library in
/// well under a second by tiers -- the name index for the starts-with rows, symbol_trigrams for the contains rows, a
/// scan only when the cheaper tiers leave the list short. Its rows must be the rows of the 1.70 single-scan SQL.</summary>
/// <remarks>The reference is the PLUGIN170 statement with s.id added as the last sort key: the old statement sorted
/// equal names in no defined order, so two runs of IT could already cut a tie differently.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T2c4.Common;

type
  /// <summary>BuildSymbolSql against the single-scan reference on a generated library.</summary>
  [TestFixture]
  [Category('v170blibspeed2')]
  TDLV170bSymbolSqlTest = class
  strict private
    FFx  : TC4Fx;
    FRoot: string;
    FLib : string;
    function Rows(const pDb, pSql: string): string;
    procedure SameAsReference(const pDb: string; out pFull, pEmpty, pLate: Integer);
  public
    /// <summary>Writes the generated library units and indexes them.</summary>
    [SetupFixture] procedure SetupFixture;
    /// <summary>Frees the work folder.</summary>
    [TearDownFixture] procedure TearDownFixture;
    /// <summary>Every typed text and mode: the same rows in the same order as the reference.</summary>
    [Test] procedure Q1_RowsEqualTheSingleScan;
    /// <summary>A database whose trigram fill is still owed (trigram_fill_pending, no trigram rows): still equal.</summary>
    [Test] procedure Q2_PendingTrigramsFallBackToTheScan;
    /// <summary>The shape: contains of 3+ letters asks symbol_trigrams, the scans carry a limit that can be 0.</summary>
    [Test] procedure Q3_TiersInTheStatement;
  end;

implementation

uses
  System.SysUtils,
  System.Classes,
  System.IOUtils,
  DragLint.Plugin.SymbolRow,
  DLT.Process,
  DLT.T4ds1.Common,
  DLT.T4f.Common,
  DLT.T4fS10.Common;

type
  TCase = record
    Text: string;
    Mode: TSymbolMatchMode;
  end;

const
  CapRows   = SYMBOL_RESULT_CAP + 1;
  ManyOd    = 130;
  SomeCod   = 20;
  SomeOrder = 12;

function C(const pText: string; pMode: TSymbolMatchMode): TCase;
begin
  Result.Text:= pText;
  Result.Mode:= pMode;
end;

function Cases: TArray<TCase>;
begin
  Result:= nil;
  for var M: TSymbolMatchMode in [smmAnywhere, smmContains, smmStarts] do
    for var T: string in ['od', 'OD', 'odd', 'od1', 'cod', 'odn', 'ordd', 'o', 'd', 'a_b', '_b', 'qzx', 'zzzz', 'o''d', 'x%',
      'done', 'oxd', 'xy', 'ab', 'abc'] do
      Result:= Result + [C(T, M)];
end;

{ The PLUGIN170 statement (1.70.0-alpha, e7c2e7540), s.id added as the last sort key. }
function ReferenceSql(const pText: string; pMode: TSymbolMatchMode): string;

  function LikeChar(pCh: Char): string;
  begin
    if CharInSet(pCh, ['%', '_', '!']) then Result:= '!' + pCh
    else if pCh = '''' then Result:= ''''''
    else Result:= pCh;
  end;

var
  LText, LLike, LRaw, LGlob, LAnywhere, LPattern: string;
begin
  LText:= LowerCase(Trim(StringReplace(pText, '"', '', [rfReplaceAll])));
  if LText = '' then Exit('');
  if Length(LText) = 1 then pMode:= smmStarts;
  LLike:= '';
  LRaw:= StringReplace(LText, '''', '''''', [rfReplaceAll]);
  LAnywhere:= '%';
  LGlob:= '*';
  for var LCh: Char in LText do
  begin
    LLike:= LLike + LikeChar(LCh);
    LAnywhere:= LAnywhere + LikeChar(LCh) + '%';
    LGlob:= LGlob + (if CharInSet(LCh, ['a'..'z']) then UpperCase(LCh) else '[' + (if LCh = '''' then '''''' else LCh) + ']') + '*';
  end;
  case pMode of
    smmStarts  : LPattern:= LLike + '%';
    smmContains: LPattern:= '%' + LLike + '%';
  else
    LPattern:= LAnywhere;
  end;
  Result:= 'SELECT s.kind, s.name, s.qualified_name, f.path, s.start_line FROM symbols s JOIN files f ON f.id = s.file_id'
    + ' WHERE lower(s.name) LIKE ''' + LPattern + ''' ESCAPE ''!'''
    + ' ORDER BY CASE WHEN lower(s.name) = ''' + LRaw + ''' THEN 0'
    + ' WHEN lower(s.name) LIKE ''' + LLike + '%'' ESCAPE ''!'' THEN 1'
    + ' WHEN lower(s.name) LIKE ''%' + LLike + '%'' ESCAPE ''!'' THEN 2'
    + ' WHEN s.name GLOB ''' + LGlob + ''' THEN 3 ELSE 4 END, length(s.name), s.name, s.id'
    + ' LIMIT ' + IntToStr(CapRows);
end;

{ One generated library unit: a routine per name, declared in the interface. }
procedure WriteUnit(const pPath, pUnit: string; const pNames: TArray<string>);
var
  Text: TStringBuilder;
begin
  Text:= TStringBuilder.Create;
  try
    Text.Append('unit ' + pUnit + ';'#13#10#13#10'interface'#13#10#13#10);
    for var N: string in pNames do Text.Append('procedure ' + N + ';'#13#10);
    Text.Append(#13#10'implementation'#13#10#13#10);
    for var N: string in pNames do Text.Append('procedure ' + N + ';'#13#10'begin'#13#10'end;'#13#10#13#10);
    Text.Append('end.'#13#10);
    TFile.WriteAllText(pPath, Text.ToString, TEncoding.ASCII);
  finally
    Text.Free;
  end;
end;

procedure TDLV170bSymbolSqlTest.SetupFixture;
var
  Names: TArray<string>;
begin
  FFx  := TC4Fx.Create('v170b-symsql');
  FRoot:= TPath.Combine(FFx.Work, 'lib');
  TDirectory.CreateDirectory(FRoot);
  Names:= ['Od', 'Oxd', 'Xa_bY', 'XabY', 'CodeX', 'ObjectDefault', 'QuizXy', 'QzX', 'AbC', 'ABC_', 'Xy', 'A', 'B', 'Ab'];
  for var I: Integer:= 1 to ManyOd do Names:= Names + [Format('Od%d', [I])];
  for var I: Integer:= 1 to SomeCod do Names:= Names + [Format('Cod%d', [I])];
  for var I: Integer:= 1 to SomeOrder do Names:= Names + [Format('OrderDone%d', [I]), Format('Oxdx%d', [I])];
  WriteUnit(TPath.Combine(FRoot, 'SqlLibA.pas'), 'SqlLibA', Names);
  { the same names again: ties that only the id orders }
  WriteUnit(TPath.Combine(FRoot, 'SqlLibB.pas'), 'SqlLibB', ['OD', 'Od', 'OddJob', 'CodeX', 'Od7', 'Xa_bY', 'OrderDone3']);
  FLib:= TPath.Combine(FFx.Work, 'symsql.sqlite');
  var R: TDLProcResult:= TT4S10.Eng(['index', FRoot, '--db', TT4fDb.Guard(FLib), '--platform', 'Win64'], FFx.Work);
  Assert.AreEqual(0, R.ExitCode, R.Both);
end;

procedure TDLV170bSymbolSqlTest.TearDownFixture;
begin
  FFx.Free;
end;

function TDLV170bSymbolSqlTest.Rows(const pDb, pSql: string): string;
begin
  var Lines: TArray<string>:= nil;
  for var Row: TArray<string> in TT4S10.SqlRows(pDb, pSql, FFx.Work) do Lines:= Lines + [string.Join('|', Row)];
  Result:= string.Join(#10, Lines);
end;

procedure TDLV170bSymbolSqlTest.SameAsReference(const pDb: string; out pFull, pEmpty, pLate: Integer);
begin
  pFull := 0;
  pEmpty:= 0;
  pLate := 0;
  for var K: TCase in Cases do
  begin
    var Want: string:= Rows(pDb, ReferenceSql(K.Text, K.Mode));
    var Got : string:= Rows(pDb, BuildSymbolSql(K.Text, K.Mode));
    var What: string:= Format('"%s" mode %d', [K.Text, Ord(K.Mode)]);
    Assert.AreEqual(Want, Got, False, What);
    var N: Integer:= if Want = '' then 0 else Length(Want.Split([#10]));
    if N = CapRows then Inc(pFull);
    if N = 0 then Inc(pEmpty);
    { a row the scan tier adds: a match that neither starts with nor contains the text }
    for var Line: string in Want.Split([#10]) do
      if (Line <> '') and (K.Mode = smmAnywhere) and (Pos(LowerCase(K.Text), LowerCase(Line.Split(['|'])[1])) = 0) then
      begin
        Inc(pLate);
        Break;
      end;
  end;
end;

procedure TDLV170bSymbolSqlTest.Q1_RowsEqualTheSingleScan;
var
  Full, Empty, Late: Integer;
begin
  SameAsReference(FLib, Full, Empty, Late);
  Assert.IsTrue(Full > 0, 'some text must fill the list (the cut at the limit is compared)');
  Assert.IsTrue(Empty > 0, 'some text must match nothing');
  Assert.IsTrue(Late > 0, 'some anywhere text must reach the scan tier');
  Assert.AreNotEqual('', Rows(FLib, 'SELECT 1 FROM symbol_trigrams LIMIT 1'), 'the library must hold trigrams');
end;

procedure TDLV170bSymbolSqlTest.Q2_PendingTrigramsFallBackToTheScan;
var
  Full, Empty, Late: Integer;
begin
  var Owed: string:= TPath.Combine(FFx.Work, 'symsql-owed.sqlite');
  TFile.Copy(FLib, Owed, True);
  Assert.AreEqual(0, TT4.Exec(Owed, 'DELETE FROM symbol_trigrams; INSERT OR REPLACE INTO schema_meta(key, value) ' +
    'VALUES (''trigram_fill_pending'', ''1'')'));
  Assert.AreEqual('', Rows(Owed, 'SELECT 1 FROM symbol_trigrams LIMIT 1'), 'the copy must hold no trigram');
  SameAsReference(Owed, Full, Empty, Late);
  Assert.IsTrue(Full > 0);
end;

procedure TDLV170bSymbolSqlTest.Q3_TiersInTheStatement;
begin
  Assert.Contains(BuildSymbolSql('abc', smmContains), 'symbol_trigrams', 'contains of 3+ letters');
  Assert.DoesNotContain(BuildSymbolSql('abc', smmStarts), 'symbol_trigrams', 'starts-with reads the name index');
  Assert.DoesNotContain(BuildSymbolSql('ab', smmContains), 'symbol_trigrams', 'two letters have no trigram');
  Assert.Contains(BuildSymbolSql('abc', smmAnywhere), 'ELSE 0 END)', 'the scan tier is skipped when the list is full');
  Assert.DoesNotContain(BuildSymbolSql('a"b', smmAnywhere), '"', 'no double quote on the command line');
end;

initialization
  TDUnitX.RegisterTestFixture(TDLV170bSymbolSqlTest);

end.