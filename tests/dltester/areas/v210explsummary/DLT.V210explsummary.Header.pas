unit DLT.V210explsummary.Header;

/// <summary>Project Explorer unit summaries from header comments: only a comment that stands above the unit (before the unit
/// keyword, or after it and before the first code) is a unit header; a comment in the uses clause, one on a directive and change
/// history are not.</summary>

interface

uses
  DUnitX.TestFramework,
  DLT.T4e7.Common,
  DRagLint.Explorer.Types;

type
  /// <summary>Which comment at the top of a unit becomes its summary.</summary>
  [TestFixture]
  [Category('v210explsummary')]
  TDLExplSummaryHeaderTest = class
  strict private
    FFx: TT4e7Fx;
    FLoads: Integer;
    function SummaryAfter(const pRelPath, pText, pUnit: string): string;
  public
    /// <summary>Makes the scratch folder.</summary>
    [Setup] procedure Setup;
    /// <summary>Deletes the scratch folder.</summary>
    [TearDown] procedure TearDown;
    /// <summary>A comment inside the uses clause of the interface is about that clause: no summary. The same comment between
    /// the unit heading and the interface keyword is the header (positive control).</summary>
    [Test] procedure CommentInTheUsesClauseIsNoHeader;
    /// <summary>A comment that a directive follows on the next line is about that directive: no summary for the program file.
    /// A comment after a directive, with a blank line before the uses clause, is the header (positive control).</summary>
    [Test] procedure CommentOnADirectiveIsNoHeader;
    /// <summary>Change history ("Per-user direction ...: replaced the previous ...") is no summary; an owner ruling in brackets
    /// is cut off and the sentence stays (control).</summary>
    [Test] procedure ChangeHistoryIsNoHeader;
    /// <summary>The compiler-option boilerplate of a third-party unit is no summary (fixed before 2.1; control).</summary>
    [Test] procedure ThirdPartyBoilerplateIsNoHeader;
    /// <summary>Real headers stay: before the unit keyword, between heading and interface, and after a directive.</summary>
    [Test] procedure RealHeadersStay;
  end;

implementation

uses
  System.SysUtils,
  DLT.Explframe.Fixture,
  DRagLint.Explorer.Store;

const
  KINDS: array[TExplorerSummaryKind] of string = ('none', 'doc', 'class', 'header');
  UNIT_TAIL = #10'interface'#10#10'implementation'#10#10'end.'#10;
  PROGRAM_USES = 'uses'#10'  Vcl.Forms,'#10'  Shop.Login in ''ui\Shop.Login.pas'' {LoginForm},'#10 +
    '  Shop.Main in ''ui\Shop.Main.pas'' {MainForm},'#10'  Shop.Orders in ''core\Shop.Orders.pas'','#10 +
    '  Shop.Prices in ''core\Shop.Prices.pas'','#10'  Shop.Stock in ''core\Shop.Stock.pas'','#10 +
    '  Shop.Tables in ''data\Shop.Tables.pas'','#10'  Shop.Types in ''Shop.Types.pas'';'#10#10 +
    'begin'#10'  Application.Initialize;'#10'  Application.Run;'#10'end.'#10;

procedure TDLExplSummaryHeaderTest.Setup;
begin
  FFx:= TT4e7Fx.Create('v210explsummary');
end;

procedure TDLExplSummaryHeaderTest.TearDown;
begin
  FFx.Free;
end;

{ 'kind|source|text' of pUnit after pText replaced the file pRelPath of the shop fixture; a new index each time }
function TDLExplSummaryHeaderTest.SummaryAfter(const pRelPath, pText, pUnit: string): string;
begin
  FFx.CopyFixture('tests\fixtures\explorer', 'src');
  FFx.Put('src\' + pRelPath, pText);
  Inc(FLoads);
  var Db:= FFx.P('db' + IntToStr(FLoads) + '\Shop.sqlite');
  TExplorerFixture.Reindex(FFx, Db);
  var Model:= LoadExplorerModel(Db);
  for var U in Model.Units do
    if U.Name = pUnit then
      Exit(KINDS[U.Summary.Kind] + '|' + U.Summary.Source + '|' + U.Summary.Text);
  Assert.Fail('no unit ' + pUnit);
  Result:= '';
end;

procedure TDLExplSummaryHeaderTest.CommentInTheUsesClauseIsNoHeader;
const
  NOTE = '{ INTERFACE-level, and only for the shop version below -- everything else this'#10 +
    '    unit needs is in the implementation uses. }'#10;
begin
  Assert.AreEqual('none||', SummaryAfter('Shop.Types.pas', 'unit Shop.Types;'#10#10'interface'#10#10'uses'#10'  ' + NOTE +
    '  System.SysUtils;'#10#10'implementation'#10#10'end.'#10, 'Shop.Types'), 'comment in the uses clause');
  Assert.AreEqual('header||INTERFACE-level, and only for the shop version below -- everything else this unit needs is in the ' +
    'implementation uses.', SummaryAfter('Shop.Types.pas', 'unit Shop.Types;'#10#10 + NOTE + #10'interface'#10#10'uses'#10 +
    '  System.SysUtils;'#10#10'implementation'#10#10'end.'#10, 'Shop.Types'), 'control: the same comment above interface');
end;

procedure TDLExplSummaryHeaderTest.CommentOnADirectiveIsNoHeader;
const
  NOTE = '{ ----------------------------------------------------------------'#10 +
    '  MAIN-THREAD STACK RESERVE -- DO NOT DELETE AS CLUTTER.'#10#10 +
    '  A left-nested binary expression nests one node per operand, so an'#10 +
    '  N-operand chain costs N frames.'#10 +
    '  ---------------------------------------------------------------- }'#10;
begin
  Assert.AreEqual('none||', SummaryAfter('Shop.dpr', 'program Shop;'#10#10'{$APPTYPE CONSOLE}'#10#10 + NOTE +
    '{$MAXSTACKSIZE 67108864}'#10#10 + PROGRAM_USES, 'Shop'), 'comment on the stack-size directive');
  Assert.AreEqual('header||The program file of the shop.', SummaryAfter('Shop.dpr', 'program Shop;'#10#10 +
    '{$APPTYPE CONSOLE}'#10#10'{ The program file of the shop. }'#10#10 + PROGRAM_USES, 'Shop'),
    'control: a comment after a directive');
end;

procedure TDLExplSummaryHeaderTest.ChangeHistoryIsNoHeader;
begin
  Assert.AreEqual('none||', SummaryAfter('Shop.Types.pas', 'unit Shop.Types;'#10#10 +
    '{ Per-user direction (2026-05-24): replaced the previous TList<T>-backed'#10 +
    '  in-memory queue of the shop with a dedicated flusher thread and a bounded queue. }'#10 + UNIT_TAIL, 'Shop.Types'),
    'change history');
  Assert.AreEqual('header||NO-NULL date policy of the shop.', SummaryAfter('Shop.Types.pas', 'unit Shop.Types;'#10#10 +
    '{ NO-NULL date policy of the shop (owner ruling 2026-12-06, item 2). }'#10 + UNIT_TAIL, 'Shop.Types'),
    'control: a ruling in brackets is cut off');
end;

procedure TDLExplSummaryHeaderTest.ThirdPartyBoilerplateIsNoHeader;
begin
  Assert.AreEqual('none||', SummaryAfter('Shop.Types.pas', 'unit Shop.Types;'#10#10'//'#10 +
    '// You can add define''s symbol name to the'#10'// Project / Options / Delphi compiler / Conditional defines'#10 +
    '// to enable a corresponding option. You can remove symbol name to disable option.'#10'//'#10#10 +
    '//=============================================================================='#10#10 +
    '// Add additional exception''s information as custom info to bug report'#10'// {$DEFINE E_ADD_CUSTOM_INFO}'#10 +
    UNIT_TAIL, 'Shop.Types'), 'compiler-option boilerplate');
end;

procedure TDLExplSummaryHeaderTest.RealHeadersStay;
const
  CASES: array[0..3, 0..1] of string = (
    ('{ Broadcast-pipe shared types and serialization helpers. }'#10'unit Shop.Types;'#10,
      'Broadcast-pipe shared types and serialization helpers.'),
    ('unit Shop.Types;'#10#10'{ COMPFTR CLIENT-side data service. }'#10, 'COMPFTR CLIENT-side data service.'),
    ('unit Shop.Types;'#10'{$R-}'#10#10'{ TOperatorListViewModel - MVVM viewmodel for TdlgOperatorList. }'#10,
      'TOperatorListViewModel - MVVM viewmodel for TdlgOperatorList.'),
    ('unit Shop.Types;'#10#10'{ Shared types for per-call object serialization (spec docs\specs\x-design.md): the format' +
      ' selector and the soft result. }'#10, 'Shared types for per-call object serialization: the format selector and ' +
      'the soft result.'));
begin
  for var I:= 0 to High(CASES) do
    Assert.AreEqual('header||' + CASES[I, 1], SummaryAfter('Shop.Types.pas', CASES[I, 0] + UNIT_TAIL, 'Shop.Types'),
      CASES[I, 0]);
end;

initialization
  TDUnitX.RegisterTestFixture(TDLExplSummaryHeaderTest);

end.
