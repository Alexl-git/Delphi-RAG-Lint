program CalcProbe;

{ Runs the generated OnCalcFields handler of uCalc; run_fieldrepo_calcgen.ps1 compares the output. }

{$APPTYPE CONSOLE}

uses
  System.SysUtils,
  Data.DB,
  FireDAC.Stan.Def,
  FireDAC.Stan.Async,
  FireDAC.DApt,
  FireDAC.ConsoleUI.Wait,
  uCalc in 'uCalc.pas' {dmCalc: TDataModule};

var
  VData: TdmCalc;
begin
  FormatSettings.DecimalSeparator := '.';
  try
    VData := TdmCalc.Create(nil);
    try
      VData.memLines.CreateDataSet;
      VData.memLines.Append;
      VData.memLinesQTY.AsInteger := 3;
      VData.memLinesPRICE.AsFloat := 2.5;
      VData.memLines.Post;
      Writeln('total=', VData.memLinesTOTAL.AsString, ' vat=', VData.memLinesVAT.AsString, ' gross=', VData.memLinesGROSS.AsString,
        ' calls=', VData.Calls > 0);
    finally
      VData.Free;
    end;
  except
    on E: Exception do
      Writeln('EXCEPTION ', E.ClassName, ': ', E.Message);
  end;
end.
