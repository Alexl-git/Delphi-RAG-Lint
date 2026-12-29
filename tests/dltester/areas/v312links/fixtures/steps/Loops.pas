unit Loops;

interface

type
  TOther = class
    procedure Run;
  end;

  ILoop = interface
    function Tasks(ACount: Integer): ILoop;
    procedure Run;
  end;

  ILoop<T> = interface
    function Tasks(ACount: Integer): ILoop<T>;
    procedure Run;
  end;

  Par = class
    class function &For(AFirst, ALast: Integer; AStep: Integer = 1): ILoop; overload;
    class function &For(AFirst, ALast: Int64; AStep: Int64 = 1): ILoop; overload;
    class function &For<T>(const AItems: TArray<T>): ILoop<T>; overload;
    class function Two(AKey: Integer): ILoop; overload;
    class function Two(const AKey: string): TOther; overload;
  end;

procedure Work;

implementation

procedure Work;
begin
  Par.&For(1, 10).Run;
  Par.For(1, 10).Tasks(2).Run;
  Par.&For(1, 10, 2)
    .Tasks(3);
  Par.Two(1).Run;
end;

end.