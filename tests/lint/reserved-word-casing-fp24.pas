unit rwcfp24;
interface
type
  TFoo = class
  private
    FX: Integer;
    FName: string;
  public
    property X: Integer Read FX Write FX;
    property Name: string Read FName Write FName Stored True;
    property Items[I: Integer]: Integer Read FX Index 1 Default;
  end;
Function ExtImport: Integer; StdCall; External 'foo.dll';
implementation
Procedure DoWork;
Begin
end;
end.
