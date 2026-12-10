unit DLT.T4fs17.ObjectLeakSelfLinked;

/// <summary>Twin of run_object_leak_self_linked.ps1: a node that links itself into a structure is not a leak. `Cur := TNode.Create(Cur)` passes the variable being assigned to its own constructor, so the node joins the tree the routine returns; object-leak must not report `cur`, MUST still report the genuine leak `temp` (the control: "the false finding is gone" is also satisfied by the rule switching off), and treats `other` (passed as a constructor ARGUMENT) as transferred.</summary>
/// <remarks>Twin of run_object_leak_self_linked.ps1; 3 checks as the runner (1:1, same labels, same conditions). The fixture unit uOL is the runner's verbatim; `lint` is spawned with the worktree's rules directory and stdout plus stderr are scanned for `object-leak: Object "name"` (the runner merges 2&gt;&amp;1); names compare case-insensitively as PowerShell -contains does. The runner never starts node; the "node" tag of the slice was a keyword hit. Category T4fs17.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T2c4.Common;

type
  /// <summary>run_object_leak_self_linked.ps1 twin.</summary>
  [TestFixture]
  [Category('T4fs17')]
  TDLT4fs17ObjectLeakSelfLinkedTest = class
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
    procedure T1S17ObjectLeakSelfLinkedCheck(const pId: string);
  end;

implementation

uses
  System.SysUtils,
  System.RegularExpressions,
  DLT.Paths,
  DLT.T3s1.Common;

const
  FixtureSrc = '''
    unit uOL;
    interface
    type
      TNode = class
      public
        Parent: TNode;
        constructor Create(AParent: TNode);
      end;
    function BuildTree(ACount: Integer): TNode;
    function PlainLeak: TNode;
    implementation
    constructor TNode.Create(AParent: TNode);
    begin
      Parent := AParent;
    end;

    // SELF-LINKING: cur is passed to its own constructor, so each node joins the
    // tree rooted at Root, which is returned. Not a leak.
    function BuildTree(ACount: Integer): TNode;
    var
      Root, Cur: TNode;
      I: Integer;
    begin
      Root := TNode.Create(nil);
      Cur := Root;
      for I := 0 to ACount - 1 do
        Cur := TNode.Create(Cur);
      Result := Root;
    end;

    // GENUINE LEAK: created, never freed, never transferred, never returned.
    function PlainLeak: TNode;
    var
      Temp, Other: TNode;
    begin
      Other := TNode.Create(nil);
      Temp := TNode.Create(Other);
      Result := nil;
    end;
    end.
    ''';

function Reported(const pLeaked: TArray<string>; const pName: string): Boolean;
begin
  Result:= False;
  for var N: string in pLeaked do
    if SameText(N, pName) then
      Exit(True);
end;

procedure TDLT4fs17ObjectLeakSelfLinkedTest.SetupFixture;
begin
  FRec:= TC4Rec.Create;
  var Fx: TC4Fx:= TC4Fx.Create('t4fs17-objleak');
  try
    Fx.Put('uOL.pas', FixtureSrc);
    var Txt: string:= TT3.Go(Fx, ['lint', Fx.P('uOL.pas'), '--rules-dir', TDLPaths.Repo('rules')]).Both;
    var Leaked: TArray<string>:= nil;
    for var M: TMatch in TRegEx.Matches(Txt, 'object-leak: Object "(\w+)"') do
      Leaked:= Leaked + [M.Groups[1].Value];
    var Shown: string:= string.Join(',', Leaked);
    FRec.Add('self-linked tree cursor is NOT reported', not Reported(Leaked, 'cur'), 'reported: ' + Shown);
    FRec.Add('a genuine leak IS still reported', Reported(Leaked, 'temp'), 'reported: ' + Shown);
    FRec.Add('a var passed as a constructor ARG is treated as transferred', not Reported(Leaked, 'other'), 'reported: ' + Shown);
  finally
    Fx.Free;
  end;
end;

procedure TDLT4fs17ObjectLeakSelfLinkedTest.TearDownFixture;
begin
  FRec.Free;
end;

procedure TDLT4fs17ObjectLeakSelfLinkedTest.T1S17ObjectLeakSelfLinkedCheck(const pId: string);
begin
  FRec.AssertCheck(pId);
end;

initialization
  TC4Registry.Add('T1S17ObjectLeakSelfLinkedCheck', ['self-linked tree cursor is NOT reported', 'a genuine leak IS still reported',
    'a var passed as a constructor ARG is treated as transferred']);
  TDUnitX.RegisterTestFixture(TDLT4fs17ObjectLeakSelfLinkedTest);

end.
