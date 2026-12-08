import { Toaster as Sonner } from "sonner";

type ToasterProps = React.ComponentProps<typeof Sonner>;

const Toaster = ({ ...props }: ToasterProps) => (
  <Sonner
    className="toaster group"
    position="top-right"
    richColors
    toastOptions={{ classNames: { toast: "font-sans rounded-2xl" } }}
    {...props}
  />
);

export { Toaster };
