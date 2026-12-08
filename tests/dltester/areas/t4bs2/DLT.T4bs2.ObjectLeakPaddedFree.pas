unit DLT.T4bs2.ObjectLeakPaddedFree;

/// <summary>Twin of run_object_leak_padded_free.ps1 (DTEST4B slice 2, 1.68): a padded `Obj  .Free;` counts as a free for object-leak, the tight form still does, a true leak still fires, and freeing a different variable does not launder another.</summary>
/// <remarks>Spawned `lint <file>` (no index) on a scratch copy of the fixture. Test count = the runner's Check count, one test per check id. Category t4bs2.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T2c4.Common;

type
  /// <summary>run_object_leak_padded_free.ps1 twin.</summary>
  [TestFixture]
  [Category('t4bs2')]
  TDLT4bs2ObjectLeakPaddedFreeTest = class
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
    procedure T1ObjectLeakPaddedFreeCheck(const pId: string);
  end;

implementation

uses
  System.SysUtils,
  DLT.T3s1.Common,
  DLT.T4bs2.Common;

procedure TDLT4bs2ObjectLeakPaddedFreeTest.SetupFixture;
begin
  FRec:= TC4Rec.Create;
  var Fx: TC4Fx:= TC4Fx.Create('t4bs2padded');
  try
    TT4.PutFix(Fx, 'padded.pas', 'padded.pas');
    var Txt: string:= TT3.Go(Fx, ['lint', Fx.P('padded.pas')]).Both;
    var Leaks: TArray<string>:= TT4.LinesMatching(Txt, 'object-leak');
    FRec.Add('SANITY: the linter ran and produced output', Trim(Txt) <> '', Txt);
    FRec.Add('POSITIVE CONTROL: TrueLeak still fires (the rule is not switched off)', Length(Leaks) >= 1, Txt);
    var Creates: TArray<Integer>:= nil;
    var Lines: TArray<string>:= Fx.Text('padded.pas').Split([#13#10]);
    for var I: Integer:= 0 to High(Lines) do
      if Lines[I].Contains('TStringList.Create') then
        Creates:= Creates + [I + 1];
    FRec.Add('SANITY: fixture has the 5 expected Create sites', Length(Creates) = 5, IntToStr(Length(Creates)));  // dl:ok magic-literal@7a79 -- REVIEWED 2026-12-06 DTEST4B: expected fixture line number or literal copied from the runner check
    if Length(Creates) = 5 then  // dl:ok magic-literal@18be -- REVIEWED 2026-12-06 DTEST4B: expected fixture line number or literal copied from the runner check
    begin
      FRec.Add('padded `Obj  .Free;` is recognised as a free (no leak for PaddedFree)', not TT4.AtLine(Leaks, Creates[0]), string.Join(#10, Leaks));
      FRec.Add('unpadded `Obj.Free;` still recognised (no regression)', not TT4.AtLine(Leaks, Creates[1]), string.Join(#10, Leaks));
      FRec.Add('POSITIVE CONTROL: TrueLeak IS reported at its own Create line', TT4.AtLine(Leaks, Creates[2]), string.Join(#10, Leaks));
    end;
    var AFound: Boolean:= False;
    for var L: string in Leaks do
      if L.Contains('"a"') or L.Contains('"A"') then
        AFound:= True;
    FRec.Add('POSITIVE CONTROL: WrongFree -- freeing a DIFFERENT padded var does not launder A', AFound, string.Join(#10, Leaks));
  finally
    Fx.Free;
  end;
end;

procedure TDLT4bs2ObjectLeakPaddedFreeTest.TearDownFixture;
begin
  FRec.Free;
end;

procedure TDLT4bs2ObjectLeakPaddedFreeTest.T1ObjectLeakPaddedFreeCheck(const pId: string);
begin
  FRec.AssertCheck(pId);
end;

initialization
  //REGISTRY-BEGIN
  TC4Registry.Add('T1ObjectLeakPaddedFreeCheck', [
    'SANITY: the linter ran and produced output', 'POSITIVE CONTROL: TrueLeak still fires (the rule is not switched off)',
    'SANITY: fixture has the 5 expected Create sites', 'padded `Obj  .Free;` is recognised as a free (no leak for PaddedFree)',
    'unpadded `Obj.Free;` still recognised (no regression)', 'POSITIVE CONTROL: TrueLeak IS reported at its own Create line',
    'POSITIVE CONTROL: WrongFree -- freeing a DIFFERENT padded var does not launder A']);
  //REGISTRY-END
  TDUnitX.RegisterTestFixture(TDLT4bs2ObjectLeakPaddedFreeTest);

end.
