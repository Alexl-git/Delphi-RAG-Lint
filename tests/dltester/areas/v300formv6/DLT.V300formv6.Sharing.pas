unit DLT.V300formv6.Sharing;

/// <summary>The visual rules of one lint-all read the form files once.</summary>
/// <remarks>In the process of the tester, on an empty project. Category v300formv6.</remarks>

interface

uses
  DUnitX.TestFramework;

type
  /// <summary>TVisualSharing.</summary>
  [TestFixture]
  [Category('v300formv6')]
  TDLTV300VisualSharingTest = class
  public
    /// <summary>The class table is read from the rules folder of the checkout.</summary>
    [SetupFixture]
    procedure SetupFixture;
    /// <summary>Between Open and Close every Take gives the same run; after Close and before Open each Take makes its own.</summary>
    [Test]
    procedure OneRunBetweenOpenAndClose;
    /// <summary>A hold keeps its run after Close.</summary>
    [Test]
    procedure HoldOutlivesClose;
  end;

implementation

uses
  DLT.Paths,
  DRagLint.V151.Api,
  DRagLint.V280.CompilerNeeds,
  DRagLint.V300.VisualRun;

procedure TDLTV300VisualSharingTest.SetupFixture;
begin
  TCompilerNeeds.Load(TDLPaths.Repo('rules'));
end;

procedure TDLTV300VisualSharingTest.OneRunBetweenOpenAndClose;
begin
  var Project:= Default(TV151ProjectCtx);
  var Before:= TVisualSharing.Take(Project);
  var First, Second: IVisualRunHold;
  TVisualSharing.Open;
  try
    First:= TVisualSharing.Take(Project);
    Second:= TVisualSharing.Take(Project);
  finally
    TVisualSharing.Close;
  end;
  var After:= TVisualSharing.Take(Project);
  Assert.AreSame(First.Run, Second.Run, 'shared');
  Assert.AreNotSame(Before.Run, First.Run, 'before Open');
  Assert.AreNotSame(First.Run, After.Run, 'after Close');
  Assert.AreNotSame(Before.Run, After.Run, 'two runs without sharing');
end;

procedure TDLTV300VisualSharingTest.HoldOutlivesClose;
begin
  var Hold: IVisualRunHold;
  TVisualSharing.Open;
  try
    Hold:= TVisualSharing.Take(Default(TV151ProjectCtx));
  finally
    TVisualSharing.Close;
  end;
  Assert.AreEqual<NativeInt>(0, Length(Hold.Run.Tree.Forms), 'forms of an empty project');
end;

initialization
  TDUnitX.RegisterTestFixture(TDLTV300VisualSharingTest);

end.
