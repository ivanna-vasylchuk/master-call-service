import * as React from "react";
import { cn } from "@/lib/utils";

const Textarea = React.forwardRef<HTMLTextAreaElement, React.ComponentProps<"textarea">>(({ className, ...props }, ref) => (
  <textarea
    className={cn(
      "flex min-h-[80px] w-full rounded-xl border-2 border-input bg-white px-3 py-2 text-sm font-medium placeholder:text-muted-foreground/80 focus-visible:outline-none focus-visible:border-foreground focus-visible:ring-4 focus-visible:ring-secondary/60 disabled:cursor-not-allowed disabled:opacity-50",
      className,
    )}
    ref={ref}
    {...props}
  />
));
Textarea.displayName = "Textarea";

export { Textarea };
