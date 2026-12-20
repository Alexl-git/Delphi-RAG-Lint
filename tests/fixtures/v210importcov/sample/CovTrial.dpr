program CovTrial;

{$APPTYPE CONSOLE}

uses
  System.SysUtils,
  CovSample in 'CovSample.pas';

var
  Calc: TCalc;
  IntBox: TBox<Integer>;
  StrBox: TBox<string>;
begin
  Calc := TCalc.Create;
  IntBox := TBox<Integer>.Create(3);
  StrBox := TBox<string>.Create('s');
  try
    Writeln(Calc.Full(4));
    Writeln(Calc.Part(3));
    Writeln(Calc.OneLine(3));
    Writeln(Calc.Guarded('x'));
    Writeln(Calc.UseAnon(1));
    Writeln(Calc.UseNested(2));
    Writeln(AddInline(1, 2));
    Writeln(IntBox.Get);
    Writeln(StrBox.Get);
    Writeln(Calc.Work(StrToIntDef(ParamStr(1), 10)));
  finally
    StrBox.Free;
    IntBox.Free;
    Calc.Free;
  end;
  ExitCode := 7;
end.