unit DLT.T2m1.Memb;

/// <summary>Twin of run_v156_MEMB.ps1: fresh-instance-as-argument, class-passed-as-interface and indexof-result-unchecked against FIRE markers of tests\fixtures\v156\MEMB, with and without the index, their defaults and the catalogue state of the removed .scm rule.</summary>
/// <remarks>Same expectations as the runner. The engine runs in-process (TDLEngine), stdout only. Scratch folders come from TC4Fx. Category t2m1.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T2c4.Common;

type
  /// <summary>run_v156_MEMB.ps1 twin.</summary>
  [TestFixture]
  [Category('t2m1')]
  TDLT2m1MembTest = class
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
    procedure M1MembCheck(const pId: string);
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  System.Generics.Collections,
  DLT.Paths,
  DLT.TwinKit;

const
  MinControls = 3;
  FireCounts: array[0..2] of Integer = (6, 4, 3);
  Abbrs: array[0..2] of string = ('fresh', 'class', 'indexof');
  Rules: array[0..2] of string = ('fresh-instance-as-argument', 'class-passed-as-interface', 'indexof-result-unchecked');

/// <summary>Whether the rule needs the index of the project (the first two do).</summary>
function NeedsIndex(pI: Integer): Boolean;
begin
  Result:= pI < 2;
end;

/// <summary>Number of keys that end in the rule id.</summary>
function CountOf(const pKeys: TArray<string>; const pRule: string): Integer;
begin
  Result:= 0;
  for var K: string in pKeys do
    if K.EndsWith(' ' + pRule, True) then
      Inc(Result);
end;

/// <summary>The sorted, space-joined keys.</summary>
function SortedJoin(const pList: TArray<string>): string;
begin
  var A: TArray<string>:= Copy(pList);
  TArray.Sort<string>(A);
  Result:= string.Join(' ', A);
end;

// positive-control: fresh-instance-as-argument
// positive-control: class-passed-as-interface
procedure TDLT2m1MembTest.SetupFixture;
begin
  FRec:= TC4Rec.Create;
  var Fx: TC4Fx:= TC4Fx.Create('t2mmemb');
  try
    Fx.CopyFixture('tests\fixtures\v156\MEMB', 'src');
    Fx.Put('cfg.json', '{}');
    TTwinKit.Eng(Fx, ['index', Fx.P('src'), '--db', Fx.Db]);
    var Cfg: string:= Fx.P('cfg.json');
    for var I: Integer:= 0 to High(Rules) do
    begin
      var Want: TArray<string>:= TTwinKit.Wanted(Fx.P('src'), Rules[I]);
      var Got: TArray<string>:= TTwinKit.Keys(TTwinKit.Lint(Fx, ['lint-all', '--db', Fx.Db, '--config', Cfg, '--rule', Rules[I]]));
      FRec.Add(Abbrs[I] + ' controls', Length(Want) >= MinControls, IntToStr(Length(Want)));
      TTwinKit.FireEach(FRec, Abbrs[I] + ' fires', FireCounts[I], Want, TTwinKit.Minus(Want, Got));
      FRec.Add(Abbrs[I] + ' silent', Length(TTwinKit.Minus(Got, Want)) = 0, TTwinKit.Join(TTwinKit.Minus(Got, Want)));
      FRec.Add(Abbrs[I] + ' once', Length(TTwinKit.Dups(Got)) = 0, TTwinKit.Join(TTwinKit.Dups(Got)));
    end;

    // a file the index does not know
    Fx.Put('other\Lone.pas', 'unit Lone;'#13#10'interface'#13#10'implementation'#13#10'end.'#13#10);
    var OtherDb: string:= Fx.P('other.sqlite');
    TTwinKit.Eng(Fx, ['index', Fx.P('other'), '--db', OtherDb]);
    for var I: Integer:= 0 to High(Rules) do
    begin
      var Want: TArray<string>:= TTwinKit.Wanted(Fx.P('src'), Rules[I]);
      var FileName: string:= Want[0].Substring(0, Want[0].IndexOf(':'));
      var Mine: TArray<string>:= nil;
      for var W: string in Want do
        if W.StartsWith(FileName + ':') then
          Mine:= Mine + [W];
      var Got: TArray<string>:= TTwinKit.Keys(TTwinKit.Lint(Fx, ['lint', Fx.P('src\' + FileName), '--db', OtherDb, '--config', Cfg, '--rule', Rules[I]]));
      if NeedsIndex(I) then
        FRec.Add(Abbrs[I] + ' no index', Length(Got) = 0, TTwinKit.Join(Got))
      else
        FRec.Add(Abbrs[I] + ' no index', SortedJoin(Got) = SortedJoin(Mine), TTwinKit.Join(Got));
    end;

    // defaults: the first two rules are OFF, the third ON
    var Def: TArray<string>:= TTwinKit.Keys(TTwinKit.Lint(Fx, ['lint-all', '--db', Fx.Db, '--config', Cfg]));
    for var I: Integer:= 0 to High(Rules) do
    begin
      var N: Integer:= CountOf(Def, Rules[I]);
      if NeedsIndex(I) then
        FRec.Add(Abbrs[I] + ' default', N = 0, IntToStr(N) + ' findings')
      else
        FRec.Add(Abbrs[I] + ' default', N = Length(TTwinKit.Wanted(Fx.P('src'), Rules[I])), IntToStr(N) + ' findings');
    end;
    var Onn: TArray<string>:= TTwinKit.Keys(TTwinKit.Lint(Fx, ['lint-all', '--db', Fx.Db, '--config', Cfg, '--enable', Rules[0] + ',' + Rules[1]]));
    for var I: Integer:= 0 to 1 do
      FRec.Add(Abbrs[I] + ' enable', CountOf(Onn, Rules[I]) = Length(TTwinKit.Wanted(Fx.P('src'), Rules[I])), IntToStr(CountOf(Onn, Rules[I])) + ' findings');

    // the .scm rule is gone, the id stays
    FRec.Add('scm removed', not TFile.Exists(TDLPaths.Repo('rules\fresh-instance-as-argument.scm')), 'rules\fresh-instance-as-argument.scm is still there');
    FRec.Add('json removed', not TFile.Exists(TDLPaths.Repo('rules\fresh-instance-as-argument.json')), 'rules\fresh-instance-as-argument.json is still there');
    var Cat: string:= TTwinKit.Eng(Fx, ['rules', '--json']).StdOut;
    for var I: Integer:= 0 to High(Rules) do
    begin
      var Hits: Integer:= 0;
      var P: Integer:= 0;
      var Needle: string:= '"id"';
      while True do
      begin
        P:= Cat.IndexOf(Needle, P);
        if P < 0 then
          Break;
        var Rest: string:= Cat.Substring(P + Length(Needle)).TrimLeft([' ', ':', #9, #13, #10]);
        if Rest.StartsWith('"' + Rules[I] + '"') then
          Inc(Hits);
        Inc(P, Length(Needle));
      end;
      FRec.Add(Abbrs[I] + ' catalogue', Hits = 1, IntToStr(Hits) + ' times');
    end;
  finally
    Fx.Free;
  end;
end;

procedure TDLT2m1MembTest.TearDownFixture;
begin
  FRec.Free;
end;

procedure TDLT2m1MembTest.M1MembCheck(const pId: string);
begin
  FRec.AssertCheck(pId);
end;

/// <summary>The check ids of the fixture, in the order the runner prints its checks (one fires id per FIRE line).</summary>
function M1MembCheckIds: TArray<string>;
begin
  Result:= ['fresh controls'];
  Result:= Result + TTwinKit.FireIds('fresh fires', FireCounts[0]) + ['fresh silent', 'fresh once', 'class controls'] + TTwinKit.FireIds('class fires', FireCounts[1]) + ['class silent', 'class once', 'indexof controls'] + TTwinKit.FireIds('indexof fires', FireCounts[2]) + ['indexof silent', 'indexof once', 'fresh no index', 'class no index', 'indexof no index', 'fresh default', 'class default', 'indexof default', 'fresh enable', 'class enable', 'scm removed', 'json removed', 'fresh catalogue', 'class catalogue', 'indexof catalogue'];
end;

initialization
  TC4Registry.Add('M1MembCheck', M1MembCheckIds);
  TDUnitX.RegisterTestFixture(TDLT2m1MembTest);

end.