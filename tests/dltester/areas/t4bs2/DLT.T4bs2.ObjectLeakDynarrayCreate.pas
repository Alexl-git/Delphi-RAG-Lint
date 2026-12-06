unit DLT.T4bs2.ObjectLeakDynarrayCreate;

/// <summary>Twin of run_object_leak_dynarray_create.ps1 (DTEST4B slice 2, 1.68): TArray<T>.Create(...) is the dynamic-array constructor intrinsic, not an object construction: object-leak stays silent on it and still fires on a generic class and a plain class (B-08).</summary>
/// <remarks>Spawned `lint <file>` (no index) on a scratch copy of the fixture; the finding lines are matched by source line as the runner does. Test count = the runner's Check count, one test per check id. Category t4bs2.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T2c4.Common;

type
  /// <summary>run_object_leak_dynarray_create.ps1 twin.</summary>
  [TestFixture]
  [Category('t4bs2')]
  TDLT4bs2ObjectLeakDynarrayCreateTest = class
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
    procedure T1ObjectLeakDynarrayCreateCheck(const pId: string);
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  DLT.Paths,
  DLT.Process,
  DLT.TwinKit,
  DLT.T3s1.Common,
  DLT.T4bs2.Common;

procedure TDLT4bs2ObjectLeakDynarrayCreateTest.SetupFixture;
begin
  FRec:= TC4Rec.Create;
  var Fx: TC4Fx:= TC4Fx.Create('t4bs2dynarr');
  try
    TT4.PutFix(Fx, 'dynarr.pas', 'dynarr.pas');
    var Txt: string:= TT3.Go(Fx, ['lint', Fx.P('dynarr.pas')]).Both;
    var Leaks: TArray<string>:= TT4.LinesMatching(Txt, 'object-leak');
    var Src: string:= Fx.Text('dynarr.pas');
    FRec.Add('SANITY: the linter ran and produced output', Trim(Txt) <> '', Txt);
    FRec.Add('POSITIVE CONTROL: TrueLeak (TStringList.Create, never freed) still fires', TT4.AtLine(Leaks, TT4.LineRx(Src, 'Obj:= TStringList\.Create')), string.Join(#10, Leaks));
    FRec.Add('POSITIVE CONTROL: GenericLeak (TList<Integer>.Create, never freed) still fires', TT4.AtLine(Leaks, TT4.LineRx(Src, 'L:= TList<Integer>\.Create')), string.Join(#10, Leaks));
    FRec.Add('B-08: inline `var Labels:= TArray<string>.Create(..)` is not a leak', not TT4.AtLine(Leaks, TT4.LineRx(Src, 'var Labels:= TArray')), string.Join(#10, Leaks));
    FRec.Add('B-08: typed `L:= TArray<Integer>.Create(..)` is not a leak', not TT4.AtLine(Leaks, TT4.LineRx(Src, 'L:= TArray<Integer>\.Create')), string.Join(#10, Leaks));
    FRec.Add('B-08: qualified `System.TArray<string>.Create(..)` is not a leak', not TT4.AtLine(Leaks, TT4.LineRx(Src, 'L:= System\.TArray<string>\.Create')), string.Join(#10, Leaks));
    FRec.Add('exactly the 2 true leaks are reported', Length(Leaks) = 2, string.Join(#10, Leaks));
  finally
    Fx.Free;
  end;
end;

procedure TDLT4bs2ObjectLeakDynarrayCreateTest.TearDownFixture;
begin
  FRec.Free;
end;

procedure TDLT4bs2ObjectLeakDynarrayCreateTest.T1ObjectLeakDynarrayCreateCheck(const pId: string);
begin
  FRec.AssertCheck(pId);
end;

initialization
  //REGISTRY-BEGIN
  TC4Registry.Add('T1ObjectLeakDynarrayCreateCheck', [
    'SANITY: the linter ran and produced output', 'POSITIVE CONTROL: TrueLeak (TStringList.Create, never freed) still fires',
    'POSITIVE CONTROL: GenericLeak (TList<Integer>.Create, never freed) still fires', 'B-08: inline `var Labels:= TArray<string>.Create(..)` is not a leak',
    'B-08: typed `L:= TArray<Integer>.Create(..)` is not a leak', 'B-08: qualified `System.TArray<string>.Create(..)` is not a leak',
    'exactly the 2 true leaks are reported']);
  //REGISTRY-END
  TDUnitX.RegisterTestFixture(TDLT4bs2ObjectLeakDynarrayCreateTest);

end.
