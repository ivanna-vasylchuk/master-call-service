import * as React from "react";
import { cn } from "@/lib/utils";

const Input = React.forwardRef<HTMLInputElement, React.ComponentProps<"input">>(({ className, type, ...props }, ref) => (
  <input
    type={type}
    className={cn(
      "flex h-10 w-full rounded-xl border-2 border-input bg-white px-3 py-2 text-sm font-medium ring-offset-background placeholder:text-muted-foreground/80 placeholder:font-normal focus-visible:outline-none focus-visible:border-foreground focus-visible:ring-4 focus-visible:ring-secondary/60 disabled:cursor-not-allowed disabled:opacity-50",
      className,
    )}
    ref={ref}
    {...props}
  />
));
Input.displayName = "Input";

export { Input };
