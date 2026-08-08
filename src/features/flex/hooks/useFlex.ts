import { useQuery } from "@tanstack/react-query";

export function useFlexes() {
  return useQuery({
    queryKey: ["flexes"],
    queryFn: async () => {
      // @ts-ignore
      const { flexesService } = await import("@/services/flexes/FlexesService");
      return flexesService.getFlexes();
    },
  });
}
