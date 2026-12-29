unit DLT.V312refact.Signature;

/// <summary>2.12 REFACT312: `change-signature` and `create-overload` with a used unit that no index holds, and with overloads of the same number
/// of parameters.</summary>
/// <remarks>Category v312refact. Plans only; nothing is written.</remarks>

interface

uses
  DUnitX.TestFramework;

type
  /// <summary>A small project with one virtual family, one overload set and used units outside the index.</summary>
  [TestFixture]
  [Category('v312refact')]
  TDLV312SignatureTest = class
  strict private
    FWork: string;
    FDb: string;
    procedure Put(const pName, pText: string);
    procedure Index(const pUses: string);
    function Plan(const pName: string; const pChange: TArray<string>; pProject: Boolean; out pExit: Integer): string;
  public
    /// <summary>A folder of its own.</summary>
    [Setup] procedure Setup;
    /// <summary>Removes the folder.</summary>
    [TearDown] procedure TearDown;
    /// <summary>A unit that is nowhere does not stop the plan; the answer names it.</summary>
    [Test] procedure UnitFoundNowhere_IsSaid;
    /// <summary>Without a project a swap of parameters is refused: a call in that unit would still compile.</summary>
    /// <param name="pProject">True to give the project.</param>
    /// <param name="pExit">The exit code.</param>
    [Test]
    [TestCase('without the project', 'False,2')]
    [TestCase('with the project', 'True,0')]
    procedure SwapNeedsTheProject(pProject: Boolean; pExit: Integer);
    /// <summary>A unit that is in a folder of the project is read.</summary>
    /// <param name="pBody">A line of the unit.</param>
    /// <param name="pExit">The exit code.</param>
    [Test]
    [TestCase('names the routine', 'procedure Go(S: TShape); begin S.Scale(1, 2); end;|2', '|')]
    [TestCase('names it in a comment', 'procedure Go; begin end; // Scale|0', '|')]
    [TestCase('does not name it', 'procedure Go; begin end;|0', '|')]
    procedure UnitOnDisk_IsRead(const pBody: string; pExit: Integer);
    /// <summary>A unit behind that unit is read too.</summary>
    [Test] procedure UnitBehindIt_IsReadToo;
    /// <summary>A private method can have no caller elsewhere, whatever the other unit holds.</summary>
    [Test] procedure PrivateMethod_NeedsNoOtherUnit;
    /// <summary>One of two overloads with two parameters.</summary>
    /// <param name="pName">The name.</param>
    /// <param name="pLine">The line; 0 for none.</param>
    /// <param name="pBefore">The parameters in the plan.</param>
    [Test]
    [TestCase('by types', 'Shapes.TShape.Tint(string, integer)|0|(A: string; B: Integer)', '|')]
    [TestCase('by types and count', 'Shapes.TShape.Tint/2(Integer;Integer)|0|(A: Integer; B: Integer)', '|')]
    [TestCase('by the line of the heading', 'Shapes.TShape.Tint|8|(A: string; B: Integer)', '|')]
    [TestCase('by a line of the body', 'Shapes.TShape.Tint|20|(A: Integer; B: Integer)', '|')]
    procedure OverloadIsFound(const pName: string; pLine: Integer; const pBefore: string);
    /// <summary>The answer to an ambiguous name lists the overloads with line and types.</summary>
    [Test] procedure AmbiguousName_ListsTheOverloads;
    /// <summary>`create-overload` takes the same addresses.</summary>
    /// <param name="pName">The name.</param>
    /// <param name="pLine">The line; 0 for none.</param>
    /// <param name="pExisting">The parameters of the routine found.</param>
    [Test]
    [TestCase('by types', 'Shapes.TShape.Tint(string,Integer)|0|(A: string; B: Integer)', '|')]
    [TestCase('by the line', 'Shapes.TShape.Tint|7|(A: Integer; B: Integer)', '|')]
    procedure CreateOverload_TakesThem(const pName: string; pLine: Integer; const pExisting: string);
    /// <summary>A change that lets a call of a sibling go to the changed overload is refused.</summary>
    [Test] procedure CallThatCouldMove_IsRefused;
    /// <summary>The other overload may stand in the ancestor, in a descendant or in another unit.</summary>
    /// <param name="pDecl">Declarations of the unit.</param>
    /// <param name="pCode">Its implementation.</param>
    /// <param name="pName">The routine that changes: B is removed.</param>
    /// <param name="pExit">The exit code.</param>
    [Test]
    [TestCase('in the ancestor', 'TA = class procedure Go(X: Int64); overload; end; TB = class(TA) procedure Go(A: Integer; B: string); overload; end;|procedure TA.Go(X: Int64); begin end; ' +
      'procedure TB.Go(A: Integer; B: string); begin end; procedure Test(T: TB; I: Int64); begin T.Go(I); end;|Sets.TB.Go|2', '|')]
    [TestCase('in a descendant', 'TA = class procedure Go(A: Integer; B: string); overload; end; TB = class(TA) procedure Go(X: Int64); overload; end;|procedure TB.Go(X: Int64); begin end; ' +
      'procedure TA.Go(A: Integer; B: string); begin end; procedure Test(T: TB; I: Int64); begin T.Go(I); end;|Sets.TA.Go|2', '|')]
    [TestCase('the ancestor takes text', 'TA = class procedure Go(X: string); overload; end; TB = class(TA) procedure Go(A: Integer; B: string); overload; end;|procedure TA.Go(X: string); begin end; ' +
      'procedure TB.Go(A: Integer; B: string); begin end; procedure Test(T: TB); begin T.Go(''''); end;|Sets.TB.Go|0', '|')]
    [TestCase('in a class of its own', 'TA = class procedure Go(X: Int64); overload; end; TB = class procedure Go(A: Integer; B: string); overload; end;|procedure TA.Go(X: Int64); begin end; ' +
      'procedure TB.Go(A: Integer; B: string); begin end; procedure Test(T: TA; I: Int64); begin T.Go(I); end;|Sets.TB.Go|0', '|')]
    [TestCase('a class with the name of its ancestor', 'TA = class(Shapes.TA) procedure Go(A: Integer; B: string); overload; end;|procedure TA.Go(A: Integer; B: string); begin end;|Sets.TA.Go|0', '|')]
    procedure SiblingElsewhere(const pDecl, pCode, pName: string; pExit: Integer);
    /// <summary>A call in the branch of a conditional that the index did not read is no call the index knows: the change would leave it behind. It is refused with
    /// its place; a comment there, a call that was read, and a unit that cannot reach the class are no reason.</summary>
    /// <param name="pBody">The body of a routine in a second unit.</param>
    /// <param name="pUses">The unit it uses.</param>
    /// <param name="pOverload">True = create-overload, else change-signature.</param>
    /// <param name="pExit">The expected exit code.</param>
    [Test]
    [TestCase('a call', '{$IFDEF OTHER}^  S.Hop(1);^  {$ENDIF}|Hops|False|2', '|')]
    [TestCase('a call for create-overload', '{$IFDEF OTHER}^  S.Hop(1);^  {$ENDIF}|Hops|True|2', '|')]
    [TestCase('a comment', '{$IFDEF OTHER}^  // S.Hop(1);^  {$ENDIF}|Hops|False|0', '|')]
    [TestCase('a call that was read', '{$IFNDEF OTHER}^  S.Hop(1);^  {$ENDIF}|Hops|False|0', '|')]
    [TestCase('a unit that cannot reach it', '{$IFDEF OTHER}^  S.Hop(1);^  {$ENDIF}|Known|False|0', '|')]
    procedure BranchNotRead(const pBody, pUses: string; pOverload: Boolean; pExit: Integer);
    /// <summary>A call that the index gives to one of two overloads without certainty may mean the other one: a change of either refuses and names the call.</summary>
    /// <param name="pName">The overload to change.</param>
    [Test]
    [TestCase('the one the index names', 'Finds.TFinder.Find(Pointer;Integer)')]
    [TestCase('the other one', 'Finds.TFinder.Find(string;Integer)')]
    procedure UncertainCall_CountsForEachOverload(const pName: string);
    /// <summary>The overload of a static method is static too: a class method of a record does not compile without it.</summary>
    [Test] procedure OverloadOfStatic_IsStatic;
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  System.StrUtils,
  DLT.Engine,
  DLT.WorkDir;

const
  AREA = 'v312refact';
  LINE_BREAK = #13#10;
  EXIT_REFUSED = 2;
  SOURCE = 'unit Shapes;^interface^uses %s;^type^  TShape = class^    procedure Scale(A, B: Integer); virtual;^    procedure Tint(A: Integer; B: Integer); overload;^' +
    '    procedure Tint(A: string; B: Integer); overload;^    procedure Tint(A: string); overload;^  private^    procedure Hide(A, B: Integer); virtual;^  end;^' +
    '  TBox = class(TShape)^    procedure Scale(A, B: Integer); override;^  end;^implementation^procedure TShape.Scale(A, B: Integer);^begin^end;^' +
    'procedure TShape.Tint(A: Integer; B: Integer);^begin^end;^procedure TShape.Tint(A: string; B: Integer);^begin^end;^procedure TShape.Tint(A: string);^begin^end;^' +
    'procedure TShape.Hide(A, B: Integer);^begin^end;^procedure TBox.Scale(A, B: Integer);^begin^  inherited Scale(A, B);^end;^' +
    'type^  TPen = class^    procedure Draw(A: Int64); overload;^    procedure Draw(A: Integer; B: string); overload;^  end;^procedure TPen.Draw(A: Int64);^begin^end;^' +
    'procedure TPen.Draw(A: Integer; B: string);^begin^end;^procedure Use(P: TPen; S: TShape);^var^  I: Int64;^begin^  I:= 1;^  P.Draw(I);^  S.Tint(1, 2);^end;^end.^';
  OTHER = 'unit %s;^interface^uses %s;^implementation^%s^end.^';

procedure TDLV312SignatureTest.Setup;
begin
  FWork:= TDLWorkDir.New(AREA);
  FDb:= TPath.Combine(FWork, 'shapes.sqlite');
  TDirectory.CreateDirectory(TPath.Combine(FWork, 'extra'));
  Put('App.dpr', 'program App;^uses Shapes in ''Shapes.pas'';^begin^end.^');
  Put('App.dproj', '<Project><PropertyGroup><MainSource>App.dpr</MainSource><DCC_UnitSearchPath>extra</DCC_UnitSearchPath></PropertyGroup>' +
    '<ItemGroup><DCCReference Include="Shapes.pas"/></ItemGroup></Project>');
end;

procedure TDLV312SignatureTest.TearDown;
begin
  TDLWorkDir.Drop(FWork);
end;

procedure TDLV312SignatureTest.Put(const pName, pText: string);
begin
  TFile.WriteAllText(TPath.Combine(FWork, pName), pText.Replace('^', LINE_BREAK), TEncoding.ASCII);
end;

procedure TDLV312SignatureTest.Index(const pUses: string);
begin
  Put('Shapes.pas', Format(SOURCE, [pUses]));
  var Ran: TDLRunResult:= TDLEngine.Run(['index', TPath.Combine(FWork, 'Shapes.pas'), '--db', FDb, '--library-db', 'none'], FWork);
  Assert.AreEqual(0, Ran.ExitCode, Ran.Both);
end;

{ The library is an index of its own without the units in question: every unit it lacks is an open question. }
function TDLV312SignatureTest.Plan(const pName: string; const pChange: TArray<string>; pProject: Boolean; out pExit: Integer): string;
begin
  var Lib: string:= TPath.Combine(FWork, 'lib.sqlite');
  if not TFile.Exists(Lib) then
  begin
    Put('Known.pas', 'unit Known;^interface^implementation^end.^');
    TDLEngine.Run(['index', TPath.Combine(FWork, 'Known.pas'), '--db', Lib, '--library-db', 'none'], FWork);
  end;
  var Args: TArray<string>:= [if StartsText('--signature', pChange[0]) then 'create-overload' else 'change-signature', '--name', pName, '--db', FDb, '--library-db', Lib];
  Args:= Args + pChange;
  if pProject then Args:= Args + ['--project', TPath.Combine(FWork, 'App.dproj')];
  var Ran: TDLRunResult:= TDLEngine.Run(Args, FWork);
  pExit:= Ran.ExitCode;
  Result:= Ran.Both;
end;

procedure TDLV312SignatureTest.UnitFoundNowhere_IsSaid;
begin
  Index('Gone');
  var ExitCode: Integer;
  var Text: string:= Plan('Shapes.TShape.Scale', ['--add', 'C: Integer=0'], True, ExitCode);
  Assert.AreEqual(0, ExitCode, Text);
  Assert.Contains(Text, 'not seen: Gone (Shapes.pas:3)');
end;

procedure TDLV312SignatureTest.SwapNeedsTheProject(pProject: Boolean; pExit: Integer);
begin
  Index('Gone');
  var ExitCode: Integer;
  var Text: string:= Plan('Shapes.TShape.Scale', ['--order', 'B,A'], pProject, ExitCode);
  Assert.AreEqual(pExit, ExitCode, Text);
  Assert.Contains(Text, if pProject then 'not seen: Gone' else 'pass --project');
end;

procedure TDLV312SignatureTest.UnitOnDisk_IsRead(const pBody: string; pExit: Integer);
begin
  Put('extra\Third.pas', Format(OTHER, ['Third', 'Known', pBody]));
  Index('Third');
  var ExitCode: Integer;
  var Text: string:= Plan('Shapes.TShape.Scale', ['--order', 'B,A'], True, ExitCode);
  Assert.AreEqual(pExit, ExitCode, Text);
  if pExit = EXIT_REFUSED then Assert.Contains(Text, 'Third.pas names Scale') else Assert.DoesNotContain(Text, 'not seen');
end;

procedure TDLV312SignatureTest.UnitBehindIt_IsReadToo;
begin
  Put('extra\Third.pas', Format(OTHER, ['Third', 'Fourth', '']));
  Put('extra\Fourth.pas', Format(OTHER, ['Fourth', 'Known', 'type TPart = class(TShape) procedure Scale(A, B: Integer); override; end;']));
  Index('Third');
  var ExitCode: Integer;
  var Text: string:= Plan('Shapes.TShape.Scale', ['--order', 'B,A'], True, ExitCode);
  Assert.AreEqual(EXIT_REFUSED, ExitCode, Text);
  Assert.Contains(Text, 'Fourth.pas names Scale');
end;

procedure TDLV312SignatureTest.PrivateMethod_NeedsNoOtherUnit;
begin
  Index('Gone');
  var ExitCode: Integer;
  var Text: string:= Plan('Shapes.TShape.Hide', ['--order', 'B,A'], False, ExitCode);
  Assert.AreEqual(0, ExitCode, Text);
  Assert.DoesNotContain(Text, 'not seen');
end;

procedure TDLV312SignatureTest.OverloadIsFound(const pName: string; pLine: Integer; const pBefore: string);
begin
  Index('Known');
  var ExitCode: Integer;
  var Text: string:= Plan(pName, ['--add', 'C: Integer=0', '--line', IntToStr(pLine)], False, ExitCode);
  Assert.AreEqual(0, ExitCode, Text);
  Assert.Contains(Text, 'before: ' + pBefore);
end;

procedure TDLV312SignatureTest.AmbiguousName_ListsTheOverloads;
begin
  Index('Known');
  var ExitCode: Integer;
  var Text: string:= Plan('Shapes.TShape.Tint/2', ['--add', 'C: Integer=0'], False, ExitCode);
  Assert.AreEqual(EXIT_REFUSED, ExitCode, Text);
  Assert.Contains(Text, 'Shapes.pas:7 (Integer, Integer); Shapes.pas:8 (string, Integer)');
  Assert.Contains(Text, '--line N');
  Text:= Plan('Shapes.TShape.Tint(Boolean)', ['--add', 'C: Integer=0'], False, ExitCode);
  Assert.AreEqual(EXIT_REFUSED, ExitCode, Text);
  Assert.Contains(Text, 'there is: Shapes.pas:7');
end;

procedure TDLV312SignatureTest.CreateOverload_TakesThem(const pName: string; pLine: Integer; const pExisting: string);
begin
  Index('Known');
  var ExitCode: Integer;
  var Text: string:= Plan(pName, ['--signature', 'X: Boolean', '--body-args', if pExisting.Contains('string') then ''''',0' else '0,0', '--line', IntToStr(pLine), '--plan'], False, ExitCode);
  Assert.AreEqual(0, ExitCode, Text);
  Assert.Contains(Text, 'existing: ' + pExisting);
end;

procedure TDLV312SignatureTest.CallThatCouldMove_IsRefused;
begin
  Index('Known');
  var ExitCode: Integer;
  var Text: string:= Plan('Shapes.TPen.Draw(Integer,string)', ['--remove', 'B'], False, ExitCode);
  Assert.AreEqual(EXIT_REFUSED, ExitCode, Text);
  Assert.Contains(Text, 'overload-collision');
  Assert.Contains(Text, 'could both take the call at Shapes.pas');
end;

procedure TDLV312SignatureTest.SiblingElsewhere(const pDecl, pCode, pName: string; pExit: Integer);
begin
  Put('Sets.pas', Format('unit Sets;^interface^uses Known;^type %s^implementation^%s^end.^', [pDecl.Replace('; TB = ', ';^  TB = ').Replace('procedure', '^    procedure').Replace(' end;', '^  end;'), pCode.Replace(' procedure ', '^procedure ').Replace('begin ', '^begin^  ').Replace(' end;', '^end;')]));
  var Ran: TDLRunResult:= TDLEngine.Run(['index', TPath.Combine(FWork, 'Sets.pas'), '--db', FDb, '--library-db', 'none'], FWork);
  Assert.AreEqual(0, Ran.ExitCode, Ran.Both);
  var ExitCode: Integer;
  var Text: string:= Plan(pName, ['--remove', 'B'], False, ExitCode);
  Assert.AreEqual(pExit, ExitCode, Text);
  if pExit = EXIT_REFUSED then Assert.Contains(Text, 'could both take the call at Sets.pas');
end;

procedure TDLV312SignatureTest.BranchNotRead(const pBody, pUses: string; pOverload: Boolean; pExit: Integer);
begin
  Put('Hops.pas', 'unit Hops;^interface^uses Known;^type^  THop = class^    procedure Hop(A: Integer); overload;^  end;^implementation^procedure THop.Hop(A: Integer);^begin^end;^end.^');
  Put('User.pas', Format('unit User;^interface^uses %s;^implementation^procedure Use(S: %s);^begin^  %s^end;^end.^', [pUses, if pUses = 'Hops' then 'THop' else 'TObject', pBody]));
  for var Name: string in ['Hops.pas', 'User.pas'] do
  begin
    var Ran: TDLRunResult:= TDLEngine.Run(['index', TPath.Combine(FWork, Name), '--db', FDb, '--library-db', 'none'], FWork);
    Assert.AreEqual(0, Ran.ExitCode, Ran.Both);
  end;
  var ExitCode: Integer;
  var Change: TArray<string>:= ['--add', 'B: Integer=0'];
  if pOverload then Change:= ['--signature', 'X: Boolean', '--body-args', '0', '--plan'];
  var Text: string:= Plan('Hops.THop.Hop', Change, False, ExitCode);
  Assert.AreEqual(pExit, ExitCode, Text);
  if pExit = EXIT_REFUSED then
  begin
    Assert.Contains(Text, 'unread-branch');
    Assert.Contains(Text, 'User.pas:8');
  end;
end;

procedure TDLV312SignatureTest.UncertainCall_CountsForEachOverload(const pName: string);
begin
  Put('Finds.pas', 'unit Finds;^interface^uses Known;^type^  TFinder = class^    procedure Find(A: Pointer; N: Integer); overload;^    procedure Find(const A: string; N: Integer); overload;^  end;^' +
    'implementation^procedure TFinder.Find(A: Pointer; N: Integer);^begin^end;^procedure TFinder.Find(const A: string; N: Integer);^begin^end;^procedure Use(F: TFinder);^begin^' +
    '  F.Find(Foreign, 1);^end;^end.^'); { Foreign is of a unit without source: with a literal the index knows the overload since 2.12 }
  var Ran: TDLRunResult:= TDLEngine.Run(['index', TPath.Combine(FWork, 'Finds.pas'), '--db', FDb, '--library-db', 'none'], FWork);
  Assert.AreEqual(0, Ran.ExitCode, Ran.Both);
  var ExitCode: Integer;
  var Text: string:= Plan(pName.Replace(';', ','), ['--add', 'B: Integer=0'], False, ExitCode);
  Assert.AreEqual(EXIT_REFUSED, ExitCode, Text);
  Assert.Contains(Text, 'ambiguous-caller');
  Assert.Contains(Text, 'Finds.pas:18');
end;

procedure TDLV312SignatureTest.OverloadOfStatic_IsStatic;
begin
  Put('Recs.pas', 'unit Recs;^interface^uses Known;^type^  TRec = record^    class function Log(A: Integer): Integer; static;^  end;^implementation^' +
    'class function TRec.Log(A: Integer): Integer;^begin^  Result:= A;^end;^end.^');
  var Ran: TDLRunResult:= TDLEngine.Run(['index', TPath.Combine(FWork, 'Recs.pas'), '--db', FDb, '--library-db', 'none'], FWork);
  Assert.AreEqual(0, Ran.ExitCode, Ran.Both);
  var ExitCode: Integer;
  var Text: string:= Plan('Recs.TRec.Log', ['--signature', 'X: Boolean', '--body-args', '0', '--preview-json'], False, ExitCode);
  Assert.AreEqual(0, ExitCode, Text);
  Assert.Contains(Text, 'class function Log(A: Integer): Integer; overload; static;');
  Assert.Contains(Text, 'class function Log(X: Boolean): Integer; overload; static;');
end;

initialization
  TDUnitX.RegisterTestFixture(TDLV312SignatureTest);

end.