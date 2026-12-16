unit DLT.V169alias.GateProxy;

/// <summary>1.69 EXT169-ALIAS gate-2 PROXY (lane design D6): row counts and collector cost of the
/// alias facts over a list of source files, measured without a DB writer.</summary>
/// <remarks>Opt-in measurement, not a battery check: it runs only when DLT_ALIAS_GATE_LIST names a
/// text file with one source path per line (made from a DB COPY's files table); otherwise it passes
/// with "not requested". Result: one TSV line per run appended to DLT_ALIAS_GATE_OUT (default: the
/// list path + '.out.tsv') -- files, parse ms, collector ms, routines, slots, events, summaries,
/// cap hits. Parse time is the tree-sitter parse of the same bytes (the A side of the proxy); the
/// collector time is the B-minus-A cost. Reads source files only; writes only the output file.
/// Category v169aliasgate (not v169alias, so the battery's category shard never runs it).</remarks>

interface

uses
  DUnitX.TestFramework;

type
  /// <summary>Alias-facts cost and volume over a file list (opt-in).</summary>
  [TestFixture]
  [Category('v169aliasgate')]
  TDLV169AliasGateProxyTest = class
  public
    /// <summary>Measures the list named by DLT_ALIAS_GATE_LIST; passes "not requested" without it.</summary>
    [Test] procedure MeasureList;
  end;

implementation

uses
  System.SysUtils,
  System.Classes,
  System.IOUtils,
  System.Diagnostics,
  DRagLint.Diagnostics.ParseCache,
  DRagLint.Index.AliasFacts;

const
  ENV_LIST = 'DLT_ALIAS_GATE_LIST';
  ENV_OUT = 'DLT_ALIAS_GATE_OUT';
  OUT_SUFFIX = '.out.tsv';
  TAB = #9;

procedure TDLV169AliasGateProxyTest.MeasureList;
var
  ListPath, OutPath, F: string;
  Files: TStringList;
  PF: TParsedFile;
  Rows: TArray<TAliasRoutineRows>;
  R: TAliasRoutineRows;
  SwParse, SwColl: TStopwatch;
  NFiles, NFail: Integer;
  NRout, NSlots, NEvents, NSums: Int64;
  Line: string;
begin
  ListPath:= GetEnvironmentVariable(ENV_LIST);
  if (ListPath = '') or not TFile.Exists(ListPath) then
  begin
    Assert.Pass('SKIP: not requested (' + ENV_LIST + ' unset)');
    Exit;
  end;
  OutPath:= GetEnvironmentVariable(ENV_OUT);
  if OutPath = '' then OutPath:= ListPath + OUT_SUFFIX;
  Files:= TStringList.Create;
  try
    Files.LoadFromFile(ListPath, TEncoding.UTF8);
    SwParse:= TStopwatch.Create;
    SwColl:= TStopwatch.Create;
    NFiles:= 0;
    NFail:= 0;
    NRout:= 0;
    NSlots:= 0;
    NEvents:= 0;
    NSums:= 0;
    for F in Files do
    begin
      if (Trim(F) = '') or not TFile.Exists(Trim(F)) then Continue;
      SwParse.Start;
      PF:= TAstParseCache.Get(Trim(F));
      SwParse.Stop;
      if PF.Tree = nil then
      begin
        Inc(NFail);
        Continue;
      end;
      Inc(NFiles);
      SwColl.Start;
      Rows:= TAliasFacts.CollectTree(PF.Tree.RootNode, PF.Src, ChangeFileExt(ExtractFileName(Trim(F)), ''));
      SwColl.Stop;
      for R in Rows do
      begin
        Inc(NRout);
        Inc(NSlots, Length(R.Slots));
        Inc(NEvents, Length(R.Events));
        Inc(NSums, Length(R.Summaries));
      end;
      TAstParseCache.Clear; { the cache keeps every tree: 5,799 library files reached 5.8 GB }
    end;
    Line:= FormatDateTime('yyyy-mm-dd"T"hh:nn:ss', Now) + TAB + ListPath + TAB + IntToStr(NFiles) + TAB +
      IntToStr(NFail) + TAB + IntToStr(SwParse.ElapsedMilliseconds) + TAB + IntToStr(SwColl.ElapsedMilliseconds) +
      TAB + IntToStr(NRout) + TAB + IntToStr(NSlots) + TAB + IntToStr(NEvents) + TAB + IntToStr(NSums) + TAB +
      IntToStr(TAliasFacts.Stats.CapHits) + sLineBreak;
    TFile.AppendAllText(OutPath, Line, TEncoding.ASCII);
    Assert.IsTrue(NFiles > 0, 'no file of the list parsed: ' + ListPath);
  finally
    Files.Free;
  end;
end;

initialization
  TDUnitX.RegisterTestFixture(TDLV169AliasGateProxyTest);

end.
